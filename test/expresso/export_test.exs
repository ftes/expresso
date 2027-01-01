defmodule Expresso.ExportTest do
  use ExUnit.Case, async: true

  alias Expresso.Builder
  alias Expresso.Export

  doctest Expresso.Export

  @moduletag :tmp_dir

  defp box(opts \\ []),
    do: Builder.text_box([elements: [Builder.text_area(text: "A box")]] ++ opts)

  describe "print_document/2" do
    @html ~s(<!DOCTYPE html>\n<html lang="en"><head><title>t</title></head><body></body></html>)

    test "marks the pages of the slides, with the default size and no margin" do
      html = Export.print_document(@html, Export.defaults())

      assert html =~ ~s(<html data-print="slides" lang="en">)
      assert html =~ "<style>@page { size: 1920px 1080px; margin: 0; }</style></head>"
      refute html =~ "data-print-steps"
    end

    test "marks a page for each step" do
      html = Export.print_document(@html, %{Export.defaults() | pdf_steps: :all})

      assert html =~ ~s(<html data-print="slides" data-print-steps="all" lang="en">)
    end

    test "gives the handout view no mark, and the paper of the option" do
      a4 = Export.print_document(@html, %{Export.defaults() | pdf_pages: :handout})

      assert a4 =~ ~s(<html lang="en">)
      assert a4 =~ "<style>@page { size: A4 landscape; margin: 1cm; }</style></head>"

      letter =
        Export.print_document(@html, %{
          Export.defaults()
          | pdf_pages: :handout,
            pdf_paper: :letter,
            pdf_steps: :all
        })

      assert letter =~ ~s(<html data-print-steps="all" lang="en">)
      assert letter =~ "@page { size: letter landscape; margin: 1cm; }"
    end

    test "removes loading=lazy from each image, so each image loads with the document" do
      html =
        Builder.deck(
          [
            Builder.slide("one",
              elements: [Builder.image("test/fixtures/dot.png", alt: "A dot", external: true)]
            )
          ],
          name: "deck"
        )
        |> then(&Expresso.MediaFiles.collect("talk_files", fn -> Expresso.Deck.render(&1) end))
        |> elem(0)

      assert html =~ ~s(<img loading="lazy")

      for document <- [
            Export.print_document(html, Export.defaults()),
            Export.print_document(html, %{Export.defaults() | pdf_pages: :handout}),
            Export.screen_document(html)
          ] do
        refute document =~ ~s(loading="lazy")
        assert document =~ ~s(<img src="talk_files/)
      end
    end

    test "changes only the first html tag and the first end of the head" do
      html = "<html><head></head><body><pre>&lt;html&gt; </head></pre></body></html>"
      printed = Export.print_document(html, Export.defaults())

      assert printed =~ "<pre>&lt;html&gt; </head></pre>"
      assert length(String.split(printed, "@page")) == 2
    end
  end

  describe "shots/2" do
    test "gives each number the digits of the largest number" do
      slides = for number <- 1..10, do: Builder.slide("s#{number}", elements: [box()])
      steps = Builder.slide("steps", elements: for(step <- 1..12, do: box(at: [from: step])))
      deck = Builder.deck(slides ++ [steps])

      names = fn shots -> Enum.map(shots, &elem(&1, 2)) end

      assert deck |> Export.shots(:last) |> names.() |> Enum.take(2) == [
               "slide-01.png",
               "slide-02.png"
             ]

      assert deck |> Export.shots(:last) |> List.last() == {11, 12, "slide-11.png"}

      all = Export.shots(deck, :all)
      assert length(all) == 22
      assert hd(all) == {1, 1, "slide-01-step-01.png"}
      assert List.last(all) == {11, 12, "slide-11-step-12.png"}
      assert names.(all) == Enum.sort(names.(all))
    end

    test "leaves out a hidden slide, and keeps the number of each other slide" do
      deck =
        Builder.deck([
          Builder.slide("one", elements: [box()]),
          Builder.slide("backup", elements: [box()], hidden: true),
          Builder.slide("three", elements: [box()])
        ])

      assert Export.shots(deck, :last) == [{1, 1, "slide-1.png"}, {3, 1, "slide-3.png"}]
    end

    test "keeps a hidden slide with handout_hidden true" do
      deck =
        Builder.deck(
          [
            Builder.slide("one", elements: [box()]),
            Builder.slide("backup", elements: [box()], hidden: true)
          ],
          handout_hidden: true
        )

      assert Export.shots(deck, :last) == [{1, 1, "slide-1.png"}, {2, 1, "slide-2.png"}]
    end

    test "gives no file for a deck with no slide" do
      assert Export.shots(Builder.deck([]), :all) == []
    end
  end

  describe "export/4" do
    test "gives the error of the browser before it reads the deck", %{tmp_dir: dir} do
      env = %{"EXPRESSO_CHROMIUM" => Path.join(dir, "none")}
      options = %{Export.defaults() | pdf: Path.join(dir, "deck.pdf")}

      assert {:error, message} = Export.export(Path.join(dir, "no-deck.exs"), nil, options, env)
      assert message =~ "EXPRESSO_CHROMIUM gives"
      assert message =~ "that file does not exist"
      refute File.exists?(options.pdf)
    end

    test "gives an error for a card slide that the deck does not have", %{tmp_dir: dir} do
      # The browser does not run before this error, so any file can be the browser.
      input = Path.join(dir, "deck.exs")
      File.write!(input, ~s|import Expresso.Builder\ndeck([slide("one", heading: "One")])\n|)
      options = %{Export.defaults() | card: Path.join(dir, "card.png"), card_slide: 2}

      assert Export.export(input, nil, options, %{"EXPRESSO_CHROMIUM" => input}) ==
               {:error, "--card-slide 2 names no slide. The deck has 1 slide."}

      refute File.exists?(options.card)
    end

    test "export_deck/4 returns the error of the browser before it writes a file", %{
      tmp_dir: dir
    } do
      env = %{"EXPRESSO_CHROMIUM" => Path.join(dir, "none")}
      output = Path.join(dir, "deck.html")
      options = %{Export.defaults() | pdf: Path.join(dir, "deck.pdf")}
      deck = Builder.deck([Builder.slide("one", heading: "One", elements: [])])

      assert {:error, message} = Export.export_deck(deck, output, options, env)
      assert message =~ "EXPRESSO_CHROMIUM gives"
      refute File.exists?(output)
      refute File.exists?(options.pdf)
    end

    test "export_deck/4 returns an error for a card slide that the deck does not have", %{
      tmp_dir: dir
    } do
      # The browser does not run before this error, so any file can be the browser.
      browser = Path.join(dir, "browser")
      File.write!(browser, "")
      output = Path.join(dir, "deck.html")
      options = %{Export.defaults() | card: Path.join(dir, "card.png"), card_slide: 2}
      deck = Builder.deck([Builder.slide("one", heading: "One", elements: [])])

      assert Export.export_deck(deck, output, options, %{"EXPRESSO_CHROMIUM" => browser}) ==
               {:error, "--card-slide 2 names no slide. The deck has 1 slide."}

      refute File.exists?(options.card)
      refute File.exists?(output)
    end
  end

  describe "card_slide/2" do
    test "counts the slides from 1, as the address does, with each hidden slide" do
      slides = [
        Builder.slide("one", elements: []),
        Builder.slide("backup", elements: [], hidden: true),
        Builder.slide("three", elements: [])
      ]

      deck = Builder.deck(slides)

      assert {:ok, %{name: "one"}} = Export.card_slide(deck, 1)
      assert {:ok, %{name: "backup"}} = Export.card_slide(deck, 2)
      assert {:ok, %{name: "three"}} = Export.card_slide(deck, 3)

      assert Export.card_slide(deck, 4) ==
               {:error, "--card-slide 4 names no slide. The deck has 3 slides."}
    end
  end
end
