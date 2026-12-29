defmodule Expresso.TocElementTest do
  use ExUnit.Case, async: true

  import Expresso.Test.HTML

  alias Expresso.Builder
  alias Expresso.Element.{Toc, TocEntry}

  doctest Toc
  doctest Expresso.SectionTransformer

  # A deck with a slide before the first section, then three sections. The
  # second section has two slides.
  defp deck(toc_slide, toc) do
    [
      Builder.slide("intro"),
      Builder.slide("why", section: "Why"),
      Builder.slide("how", section: "How"),
      Builder.slide("how more"),
      Builder.slide("end", section: "End")
    ]
    |> List.update_at(toc_slide - 1, &%{&1 | elements: [toc]})
    |> Builder.deck(name: "sections")
  end

  defp entries(document, slide) do
    for li <- LazyHTML.query(document, "#slide-#{slide} .toc-entry") do
      {LazyHTML.text(li), li |> LazyHTML.attribute("class") |> hd(),
       li |> LazyHTML.attribute("aria-current") |> List.first()}
    end
  end

  test "a toc lists each section, with a link to its first slide" do
    deck = deck(1, Builder.toc())
    [%{elements: [toc]} | _] = deck.slides

    assert [%TocEntry{text: "Why"}, %TocEntry{text: "How"}, %TocEntry{text: "End"}] =
             toc.elements

    document = document(deck)
    links = LazyHTML.query(document, "#slide-1 .toc a.goto")

    assert LazyHTML.attribute(links, "href") == ["#2", "#3", "#5"]
    assert LazyHTML.attribute(links, "data-link") == ["0", "1", "2"]

    assert document |> LazyHTML.query("#expresso-links") |> LazyHTML.text() |> JSON.decode!() ==
             [[["goto", 1]], [["goto", 2]], [["goto", 4]]]

    assert document |> LazyHTML.query("#slide-1 nav.toc") |> LazyHTML.attribute("aria-label") == [
             "Contents"
           ]
  end

  # The toc of slide 2 is in a text box. The slide has two steps, so the
  # handout view has two pages for it.
  test "a toc is a landmark in the present view, and a group in each copy of its slide" do
    box = Builder.text_box(elements: [Builder.toc()])
    later = Builder.text_area(text: "Later", at: 2)

    document =
      [
        Builder.slide("contents", elements: [Builder.toc()]),
        Builder.slide("one", section: "One", elements: [box, later])
      ]
      |> Builder.deck(name: "copies")
      |> document()

    names = fn selector ->
      document |> LazyHTML.query(selector) |> LazyHTML.attribute("aria-label")
    end

    assert names.(".screen nav.toc") == ["Contents", "Contents"]
    assert count(document, ".screen .toc") == 2

    for {copies, number} <- [{".handout", 3}, {"#menu", 2}] do
      assert names.("#{copies} div.toc[role=group]") == List.duplicate("Contents", number)
      assert count(document, "#{copies} .toc") == number
      assert texts(document, "#{copies} .toc > ol > li > a") == List.duplicate("One", number)
    end
  end

  test "a toc before the first section marks no entry" do
    document = document(deck(1, Builder.toc()))

    assert entries(document, 1) == [
             {"Why", "toc-entry toc-none", nil},
             {"How", "toc-entry toc-none", nil},
             {"End", "toc-entry toc-none", nil}
           ]
  end

  test "the section of the slide of a toc is the current entry, also on a later slide of the section" do
    for slide <- [3, 4] do
      document = document(deck(slide, Builder.toc()))

      assert entries(document, slide) == [
               {"Why", "toc-entry toc-earlier", nil},
               {"How", "toc-entry toc-current", "location"},
               {"End", "toc-entry toc-later", nil}
             ]
    end
  end

  test "the progress option gives the toc a class" do
    for progress <- Toc.progress_values() do
      class = progress |> Atom.to_string() |> String.replace("_", "-")
      document = document(deck(3, Builder.toc(progress: progress)))

      assert document |> LazyHTML.query("#slide-3 nav.toc") |> LazyHTML.attribute("class") == [
               "toc toc-#{class}"
             ]
    end

    assert_raise ArgumentError, ~r/progress/, fn -> Builder.toc(progress: :fade) end
  end

  test "reveal gives each entry its own step, and dim dims each entry when a later one shows" do
    deck = deck(1, Builder.toc(reveal: true, dim: true))
    [%{elements: [toc], metadata: metadata} | _] = deck.slides

    assert metadata.max_step == 3
    assert Enum.map(toc.elements, & &1.steps) == [[1, 2, 3], [2, 3], [3]]

    assert Enum.map(toc.elements, fn entry -> Enum.map(entry.on, & &1.steps) end) ==
             [[[2, 3]], [[3]], []]
  end

  test "without reveal, the entries show with the toc" do
    deck = deck(1, Builder.toc(at: [from: 2]))
    [%{elements: [toc], metadata: metadata} | _] = deck.slides

    assert metadata.max_step == 2
    assert toc.steps == [2]
    assert Enum.map(toc.elements, & &1.steps) == [nil, nil, nil]
  end

  test "a text box, a column and the DSL hold a toc" do
    defmodule Deck do
      use Expresso

      slide "contents" do
        text_box do
          toc()
        end

        columns do
          column do
            toc do
              reveal true
            end
          end
        end
      end

      slide "one" do
        section "One"
      end
    end

    document = Deck |> Expresso.to_deck() |> elem(1) |> document()
    assert texts(document, "#slide-1 .text-box .toc-entry") == ["One"]
    assert texts(document, "#slide-1 .column .toc-entry") == ["One"]
  end

  test "each slide gets the title of its section in its metadata" do
    deck = deck(1, Builder.toc())
    sections = Enum.map(deck.slides, &Map.get(&1.metadata, :section))
    assert sections == [nil, "Why", "How", "How", "End"]
  end

  test "a toc in a deck without a section is an error" do
    assert_raise Spark.Error.DslError,
                 ~r/a toc lists the sections of the deck, and no slide has the section option/,
                 fn ->
                   Builder.deck([Builder.slide("contents", elements: [Builder.toc()])], name: "x")
                 end
  end

  test "the title of a section is text, and not HTML" do
    deck =
      Builder.deck(
        [
          Builder.slide("contents", elements: [Builder.toc()]),
          Builder.slide("a", section: "<b>A</b>")
        ],
        name: "x"
      )

    document = document(deck)
    assert texts(document, "#slide-1 .toc-link") == ["<b>A</b>"]
    assert count(document, "#slide-1 .toc-link:not(:has(b))") == 1
  end

  test "a toc link goes to step 0 of a slide that has a step 0" do
    list = Builder.list(reveal: true, elements: [Builder.item("A"), Builder.item("B")])

    deck =
      Builder.deck(
        [
          Builder.slide("contents", elements: [Builder.toc()]),
          Builder.slide("part", section: "Part", elements: [list])
        ],
        name: "zero"
      )

    document = document(deck)
    [link] = document |> LazyHTML.query("#slide-1 .toc a.goto") |> Enum.to_list()

    assert LazyHTML.attribute(link, "href") == ["#2"]

    # Slide 1 has index 0, and slide 2 has the indexes 1, 2 and 3 from step 0.
    assert document |> LazyHTML.query("#expresso-links") |> LazyHTML.text() |> JSON.decode!() ==
             [[["goto", 1]]]
  end
end
