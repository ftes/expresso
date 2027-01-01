defmodule Expresso.GotoTest do
  use ExUnit.Case, async: true

  import Expresso.Test.HTML
  import Expresso.Test.CompileError

  alias Expresso.Element.TextArea
  alias Expresso.Goto
  alias Expresso.Presenter.{Definition, Help, Program}

  doctest Goto

  # Three slides. Slide 2 has two steps, so step 2 of slide 2 has the index 2
  # and step 1 of slide 3 has the index 3.
  defmodule LinkDeck do
    use Expresso

    name "link deck"

    slide "contents" do
      text_area(text: "The summary", goto: [slide: 3])
      image "test/fixtures/dot.png", alt: "A red dot", goto: [slide: 2, step: 2]

      list do
        item "Details" do
          goto slide: 2

          list do
            item "Inside"
          end
        end

        item "No link"

        item "By name" do
          goto slide: "summary"
        end
      end
    end

    slide "details" do
      text_area(text: "First")
      text_area(text: "Second", at: 2)
    end

    slide "summary" do
      text_area(text: "The end")
    end
  end

  defp document,
    do: document(LinkDeck)

  defp links(selector),
    do: document() |> LazyHTML.query(".screen " <> selector) |> Enum.to_list()

  # The commands of a link: the entry of the element `expresso-links` at the
  # number in `data-link`.
  defp commands(link) do
    [number] = LazyHTML.attribute(link, "data-link")

    document()
    |> LazyHTML.query("#expresso-links")
    |> LazyHTML.text()
    |> JSON.decode!()
    |> Enum.at(String.to_integer(number))
  end

  describe "new/1" do
    test "takes a slide, and a step with no default" do
      assert Goto.new(slide: 3) == {:ok, %Goto{slide: 3, step: nil}}
    end

    test "takes the name of a slide" do
      assert Goto.new(slide: "summary", step: 2) == {:ok, %Goto{slide: "summary", step: 2}}
    end

    test "refuses a value that is not a slide and a step" do
      for value <- [
            3,
            [step: 2],
            [slide: 1, page: 2],
            [slide: ""],
            [slide: :a],
            [slide: 1, step: 0],
            "x"
          ] do
        assert {:error, _message} = Goto.new(value), inspect(value)
      end
    end
  end

  describe "the document" do
    test "puts the text of a text area into a link with the address and the commands of its step" do
      [link] = links(".text-area a.goto")

      assert LazyHTML.attribute(link, "href") == ["#3"]
      assert LazyHTML.attribute(link, "data-link") == ["0"]
      assert commands(link) == [["goto", 3]]
      assert LazyHTML.text(link) =~ "The summary"
    end

    test "puts an image into a link, and the alt text names the link" do
      [link] = links(".image a.goto")

      assert LazyHTML.attribute(link, "href") == ["#2.2"]
      assert commands(link) == [["goto", 2]]
      assert link |> LazyHTML.query("img") |> LazyHTML.attribute("alt") == ["A red dot"]
    end

    test "puts the text of an item into a link, and the nested list stays outside the link" do
      [link, _by_name] = links(".item a.goto")

      assert LazyHTML.attribute(link, "href") == ["#2"]
      assert LazyHTML.text(link) =~ "Details"
      refute LazyHTML.text(link) =~ "Inside"
      assert links(".item .item") |> Enum.map_join(&LazyHTML.text/1) =~ "Inside"
    end

    test "gives a link by name the address and the commands of the slide with that name" do
      [_details, link] = links(".item a.goto")

      assert LazyHTML.attribute(link, "href") == ["#3"]
      assert commands(link) == [["goto", 3]]
    end

    test "gives each link its number in document order, and holds no commands in a link" do
      numbers = "a.goto" |> links() |> Enum.flat_map(&LazyHTML.attribute(&1, "data-link"))

      assert numbers == ["0", "1", "2", "3"]
      assert count(document(), "a.goto[data-commands]") == 0
    end

    test "gives each copy of a link the number of the link" do
      numbers =
        document()
        |> LazyHTML.query(".handout .text-area a.goto")
        |> LazyHTML.attribute("data-link")

      assert numbers != []
      assert Enum.uniq(numbers) == ["0"]
    end

    test "writes the commands of each link one time, in the order of the numbers" do
      links =
        document() |> LazyHTML.query("#expresso-links") |> LazyHTML.text() |> JSON.decode!()

      assert links == [[["goto", 3]], [["goto", 2]], [["goto", 1]], [["goto", 3]]]
    end

    test "writes no element of links for a deck without links" do
      deck = Expresso.Builder.deck([Expresso.Builder.slide("one")])

      assert count(document(deck), "#expresso-links") == 0
      assert Goto.json(Goto.resolve(deck)) == nil
    end

    test "gives no link to an element without the option" do
      assert length(links("a.goto")) == 4
      assert count(document(), ".handout a.goto") == 4
    end
  end

  describe "the verifier" do
    test "refuses a link to a slide that the deck does not have" do
      error =
        compile_error do
          defmodule Elixir.Expresso.GotoTest.NoSlide do
            use Expresso

            slide "one" do
              text_area(text: "Next", goto: [slide: 2])
            end
          end
        end

      assert Exception.message(error) =~ "goto names the slide 2, and the deck has 1 slides"
      assert Exception.message(error) =~ "deck -> slide -> one"
    end

    test "refuses a link to a step that the slide does not have" do
      error =
        compile_error do
          defmodule Elixir.Expresso.GotoTest.NoStep do
            use Expresso

            slide "one" do
              list do
                item "Two", goto: [slide: 2, step: 3]
              end
            end

            slide "two" do
              text_area(text: "a", at: 2)
            end
          end
        end

      assert Exception.message(error) =~
               "goto names the step 3 of the slide 2, and it has 2 steps"
    end
  end

  describe "the verifier and a name" do
    test "refuses a name that no slide has" do
      error =
        compile_error do
          defmodule Elixir.Expresso.GotoTest.NoName do
            use Expresso

            slide "one" do
              text_area(text: "Next", goto: [slide: "two"])
            end
          end
        end

      assert Exception.message(error) =~
               ~s(goto names the slide "two", and no slide has that name)
    end

    test "refuses a name that two slides have" do
      error =
        compile_error do
          defmodule Elixir.Expresso.GotoTest.SharedName do
            use Expresso

            slide "one" do
              text_area(text: "Next", goto: [slide: "same"])
            end

            slide "same" do
              text_area(text: "a")
            end

            slide "same" do
              text_area(text: "b")
            end
          end
        end

      assert Exception.message(error) =~
               ~s(goto names the slide "same", and 2 slides have that name: the slides 2, 3)
    end

    test "refuses a step that the named slide does not have" do
      error =
        compile_error do
          defmodule Elixir.Expresso.GotoTest.NameStep do
            use Expresso

            slide "one" do
              text_area(text: "Next", goto: [slide: "two", step: 2])
            end

            slide "two" do
              text_area(text: "a")
            end
          end
        end

      assert Exception.message(error) =~
               ~s(goto names the step 2 of the slide "two", and it has 1 steps)
    end

    test "Expresso.Builder takes a name, and refuses an unknown name" do
      import Expresso.Builder

      deck =
        deck([
          slide("one", elements: [text_area(text: "Next", goto: [slide: "two"])]),
          slide("two", elements: [text_area(text: "a")])
        ])

      [link] =
        deck
        |> document()
        |> screen("a.goto")
        |> Enum.to_list()

      assert LazyHTML.attribute(link, "href") == ["#2"]

      assert_raise Spark.Error.DslError, ~r/no slide has that name/, fn ->
        deck([slide("one", elements: [text_area(text: "Next", goto: [slide: "three"])])])
      end
    end
  end

  describe "resolve/1" do
    test "replaces the name of a link with the number of the slide" do
      link = %TextArea{text: "Next", goto: %Goto{slide: "two"}}

      slides = [
        %Expresso.Slide{name: "one", metadata: %{}, elements: [link]},
        %Expresso.Slide{name: "two", metadata: %{}, elements: []}
      ]

      deck = "deck" |> Expresso.Deck.new(%{}, slides) |> Expresso.Deck.number_slides()
      [%Expresso.Slide{elements: [resolved]} | _] = Goto.resolve(deck).slides

      assert resolved.goto.slide == 2
      assert resolved.goto.index == 0
      assert resolved.goto.commands == [{:goto, 1}]
    end

    test "raises for a link of a deck struct to a slide that it does not have" do
      link = %TextArea{text: "Next", goto: %Goto{slide: 2}}
      slide = %Expresso.Slide{name: "one", metadata: %{}, elements: [link]}
      deck = "deck" |> Expresso.Deck.new(%{}, [slide]) |> Expresso.Deck.number_slides()

      assert_raise ArgumentError, "goto names the slide 2, and the deck has 1 slides", fn ->
        Expresso.Deck.render(deck)
      end
    end
  end

  describe "the presenter" do
    test "the present view runs the commands of a link after the each commands" do
      present =
        Enum.find(
          Program.compile(Definition.presenter(), Expresso.parse(LinkDeck)).modes,
          &(&1.name == :present)
        )

      assert present.element == [{:clear, :digits}]
    end

    test "the list of keys of the present view has a row for a link" do
      rows = Definition.presenter() |> Help.rows() |> Keyword.fetch!(:present)

      assert {"Click or tap a link", "The slide and the step of the link"} in rows
    end
  end

  # Slide 2 has the steps 0 to 2, so it has the indexes 1, 2 and 3.
  describe "a target with a step 0" do
    alias Expresso.Builder

    defp zero_deck(goto) do
      [
        Builder.slide("one", elements: [Builder.text_area(text: "Link", goto: goto)]),
        Builder.slide("two",
          elements: [
            Builder.list(
              reveal: true,
              elements: [Builder.item("A"), Builder.item("B")]
            )
          ]
        ),
        Builder.slide("three")
      ]
      |> Builder.deck(name: "zero")
    end

    defp link(goto) do
      doc = goto |> zero_deck() |> document()
      [link] = doc |> LazyHTML.query(".screen a.goto") |> Enum.to_list()

      commands =
        doc |> LazyHTML.query("#expresso-links") |> LazyHTML.text() |> JSON.decode!() |> hd()

      {LazyHTML.attribute(link, "href"), commands}
    end

    test "a link with no step goes to the first step, which is step 0" do
      assert link(slide: 2) == {["#2"], [["goto", 1]]}
      assert link(slide: "two") == {["#2"], [["goto", 1]]}
    end

    test "a link with a step goes to that step" do
      assert link(slide: 2, step: 1) == {["#2.1"], [["goto", 2]]}
      assert link(slide: 2, step: 2) == {["#2.2"], [["goto", 3]]}
    end

    test "a link to a slide after it counts each entry of the slide" do
      assert link(slide: 3) == {["#3"], [["goto", 4]]}
    end

    test "a step past the maximum is an error, and a step 0 is not allowed" do
      assert {:error, _message} = Goto.new(slide: 2, step: 0)

      assert_raise Spark.Error.DslError, ~r/step 3/, fn -> zero_deck(slide: 2, step: 3) end
    end
  end
end
