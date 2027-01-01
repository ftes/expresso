defmodule Expresso.OverlayDslTest do
  use ExUnit.Case, async: true

  import Expresso.Test.CompileError
  import Spark.Test, only: [dsl_warnings: 1, refute_dsl_warnings: 1]

  alias Expresso.Element.{On, TextArea, TextBox}
  alias Expresso.Overlay

  defmodule OverlayDeck do
    use Expresso

    name "overlay deck"

    slide "pipeline" do
      steps 5

      text_box do
        at from: :next
        on :next, state: :alert

        text_area do
          text "appears, then becomes prominent"
        end
      end

      pause()

      text_box do
        at 2..5
        on [from: 4], set: [x: "400px", y: "100px"]

        text_area do
          at 2..4
          text "a text area with its own steps"
        end
      end

      text_box do
        text_area do
          text "an element without a specification"
        end
      end
    end
  end

  defmodule PlainDeck do
    use Expresso

    slide do
      text_box do
        text_area do
          text "no specification"
        end
      end
    end
  end

  defmodule LabelDeck do
    use Expresso

    slide "labels" do
      labels ["The question"]

      text_box do
        text_area do
          text "the question"
        end
      end

      pause label: "The answer"

      text_box do
        at :next

        text_area do
          text "the answer"
        end
      end
    end
  end

  defmodule StepZeroDeck do
    use Expresso

    slide "inherits" do
      list do
        reveal true
        item "one"
        item "two"
      end
    end

    slide "with the slide" do
      reveal_with_slide true

      list do
        reveal true
        item "one"
        item "two"
      end
    end
  end

  defmodule StepZeroWithSlideDeck do
    use Expresso

    reveal_with_slide true

    slide "inherits" do
      list do
        reveal true
        item "one"
      end
    end

    slide "replaces" do
      reveal_with_slide false

      list do
        reveal true
        item "one"
      end
    end
  end

  describe "step 0 and reveal_with_slide" do
    alias Expresso.Overlay.Render

    defp first_steps(deck),
      do: deck |> Expresso.parse() |> Map.fetch!(:slides) |> Enum.map(&Render.first_step/1)

    test "the option of a slide turns off the step 0 of a deck module" do
      [open, together] = Expresso.parse(StepZeroDeck).slides

      assert {Render.first_step(open), Render.steps(open)} == {0, 0..2//1}
      assert {Render.first_step(together), Render.steps(together)} == {1, 1..2//1}
    end

    test "the option of the deck gives the default, and a slide replaces it" do
      assert first_steps(StepZeroWithSlideDeck) == [1, 0]
    end

    test "the builder takes the option on a slide and on the deck" do
      alias Expresso.Builder

      list = fn ->
        Builder.list(reveal: true, elements: [Builder.item("one"), Builder.item("two")])
      end

      deck = fn slide_opts, deck_opts ->
        Builder.deck([Builder.slide("s", [elements: [list.()]] ++ slide_opts)], deck_opts)
      end

      first = fn deck -> deck.slides |> hd() |> Render.first_step() end
      steps = fn deck -> deck.slides |> hd() |> Render.steps() end

      assert first.(deck.([], [])) == 0
      assert steps.(deck.([], [])) == 0..2//1
      assert first.(deck.([reveal_with_slide: true], [])) == 1
      assert steps.(deck.([reveal_with_slide: true], [])) == 1..2//1
      assert first.(deck.([], reveal_with_slide: true)) == 1
      assert first.(deck.([reveal_with_slide: false], reveal_with_slide: true)) == 0
    end
  end

  describe "the labels of the steps" do
    test "the labels option and the label of a pause name the steps of the slide" do
      [slide] = Expresso.parse(LabelDeck).slides

      assert slide.metadata.labels == %{1 => "The question", 2 => "The answer"}
    end

    test "the builder gives the same labels" do
      alias Expresso.Builder

      text = fn words -> Builder.text_box(elements: [Builder.text_area(text: words)]) end

      deck =
        Builder.deck([
          Builder.slide("labels",
            labels: ["The question"],
            elements: [
              text.("the question"),
              Builder.pause(label: "The answer"),
              Builder.text_box(at: :next, elements: [Builder.text_area(text: "the answer")])
            ]
          )
        ])

      assert hd(deck.slides).metadata.labels ==
               hd(Expresso.parse(LabelDeck).slides).metadata.labels
    end
  end

  setup do
    [slide] = Expresso.parse(OverlayDeck).slides
    {:ok, slide: slide}
  end

  describe "the at option" do
    test "goes into the element as a specification", %{slide: slide} do
      [first, second, third] = slide.elements

      assert %TextBox{at: %Overlay{pairs: [{1, :max}]}} = first
      assert %TextBox{at: %Overlay{pairs: [{2, 5}]}} = second
      assert %TextBox{at: nil} = third
    end

    test "works on a text area", %{slide: slide} do
      [_, %TextBox{elements: [area]}, _] = slide.elements

      assert %TextArea{at: %Overlay{pairs: [{2, 4}]}} = area
    end
  end

  describe "the on entity" do
    test "holds a specification and a state", %{slide: slide} do
      [%TextBox{on: [on]} | _] = slide.elements

      assert %On{at: %Overlay{pairs: [{2, 2}]}, state: :alert, set: nil} = on
    end

    test "holds a specification and custom properties", %{slide: slide} do
      [_, %TextBox{on: [on]}, _] = slide.elements

      assert %On{at: %Overlay{pairs: [{4, :max}]}, state: nil, set: [x: "400px", y: "100px"]} =
               on
    end

    test "is an empty list without an entity", %{slide: slide} do
      assert [_, _, %TextBox{on: []}] = slide.elements
    end
  end

  describe "the transformer" do
    test "gives each :next the value of the counter, and a pause increments it", %{
      slide: slide
    } do
      [%TextBox{steps: first, on: [%On{steps: on}]}, _, _] = slide.elements

      assert first == [1, 2, 3, 4, 5]
      assert on == [2]
    end

    test "expands each specification into step numbers", %{slide: slide} do
      [_, %TextBox{steps: box, on: [%On{steps: on}], elements: [%TextArea{steps: area}]}, _] =
        slide.elements

      assert box == [2, 3, 4, 5]
      assert on == [4, 5]
      assert area == [2, 3, 4]
    end

    test "keeps nil for an element without a specification", %{slide: slide} do
      assert [_, _, %TextBox{steps: nil, elements: [%TextArea{steps: nil}]}] = slide.elements
    end

    test "removes each pause from the slide", %{slide: slide} do
      assert [%TextBox{}, %TextBox{}, %TextBox{}] = slide.elements
    end

    test "writes the maximum step number into the metadata", %{slide: slide} do
      assert slide.metadata.max_step == 5
    end

    test "gives the maximum step number 1 to a slide without a specification" do
      [slide] = Expresso.parse(PlainDeck).slides

      assert slide.metadata.max_step == 1
    end

    test "does not stop the render" do
      html = OverlayDeck |> Expresso.parse() |> Expresso.Deck.render()

      assert html =~ "appears, then becomes prominent"
      assert html =~ "an element without a specification"
    end
  end

  describe "the steps option" do
    test "goes into the slide", %{slide: slide} do
      assert slide.steps == 5
    end

    test "is the maximum, and a step above it is an error at compile time" do
      source = """
      defmodule Expresso.OverlayDslTest.TooManySteps do
        use Expresso

        slide "short" do
          steps 2

          text_box do
            at 3
          end
        end
      end
      """

      error = assert_raise Spark.Error.DslError, fn -> Code.compile_string(source) end

      assert Exception.message(error) =~ "deck -> slide -> short"
      assert Exception.message(error) =~ "the step 3 is more than the maximum step 2"
    end
  end

  describe "the verifier" do
    test "reports an on entity outside the at option" do
      error =
        compile_error do
          defmodule Elixir.Expresso.OverlayDslTest.OnOutside do
            use Expresso

            slide "outside" do
              text_box do
                at 1..2
                on 3, state: :alert
              end
            end
          end
        end

      assert Exception.message(error) =~ "deck -> slide -> outside"
      assert Exception.message(error) =~ "the on entity has the step 3"
    end

    test "reports a child element outside its parent" do
      error =
        compile_error do
          defmodule Elixir.Expresso.OverlayDslTest.ChildOutside do
            use Expresso

            slide do
              text_box do
                at 2

                text_area do
                  at 1..2
                end
              end
            end
          end
        end

      assert Exception.message(error) =~ "the text_area has the step 1"
    end
  end

  describe "the auto_reveal option" do
    defmodule AutoDeck do
      use Expresso

      slide "auto" do
        auto_reveal true

        text_box do
          text_area do
            text "first"
          end
        end

        text_box do
          text_area do
            text "second"
          end
        end
      end
    end

    test "shows each element of the slide one after the other" do
      [slide] = Expresso.parse(AutoDeck).slides
      [first, second] = slide.elements

      assert first.steps == [1, 2]
      assert second.steps == [2]
      assert slide.metadata.max_step == 2
    end

    test "changes no nested element" do
      [slide] = Expresso.parse(AutoDeck).slides
      [%TextBox{elements: [area]} | _] = slide.elements

      assert area.steps == nil
    end

    test "reports a nested element with a step at which its parent does not show" do
      error =
        compile_error do
          defmodule Elixir.Expresso.OverlayDslTest.AutoOutside do
            use Expresso

            slide "outside" do
              auto_reveal true

              text_box do
                text_area do
                  text "first"
                end
              end

              text_box do
                text_area do
                  at 1
                  text "second"
                end
              end
            end
          end
        end

      assert Exception.message(error) =~
               "the text_area has the step 1, and the text_box does not show at that step"
    end
  end

  describe "the property verifier" do
    test "gives a warning for a set key that the theme does not use" do
      warnings =
        dsl_warnings do
          defmodule Elixir.Expresso.OverlayDslTest.UnusedKey do
            use Expresso

            slide "unused" do
              text_box do
                at 1
                on 1, set: [x: "400px", blur: 0.3]
              end
            end
          end
        end

      assert [{Expresso.OverlayDslTest.UnusedKey, [{message, _location}]}] = warnings
      assert message =~ "deck -> slide -> unused"
      assert message =~ "the set key `blur` writes the custom property `--blur`"
    end

    test "gives a warning for a state that the theme does not use" do
      warnings =
        dsl_warnings do
          defmodule Elixir.Expresso.OverlayDslTest.UnusedState do
            use Expresso

            slide "glow" do
              text_box do
                at 1
                on 1, state: :glow
              end
            end
          end
        end

      assert [{Expresso.OverlayDslTest.UnusedState, [{message, _location}]}] = warnings
      assert message =~ "the state `glow` writes the custom property `--glow`"
    end

    test "refuses a state that takes the name of a property that the theme registers" do
      error =
        compile_error do
          defmodule Elixir.Expresso.OverlayDslTest.StateCollision do
            use Expresso

            slide "collision" do
              text_box do
                at 1
                on 1, state: :x
              end
            end
          end
        end

      assert Exception.message(error) =~
               ~s(the state `x` writes the custom property `--x`, and the theme registers ) <>
                 ~s(that property with the syntax "<length>")
    end

    test "refuses the state scale, which collapses each element of the deck" do
      error =
        compile_error do
          defmodule Elixir.Expresso.OverlayDslTest.StateScale do
            use Expresso

            slide "first" do
              text_box do
                text_area(text: "a")
              end
            end

            slide "second" do
              text_box do
                on 2, state: :scale
                text_area(text: "b")
              end
            end
          end
        end

      assert Exception.message(error) =~ "deck -> slide -> second"
      assert Exception.message(error) =~ "the state `scale` writes the custom property `--scale`"
    end

    test "gives a warning for a set value that does not agree with the registration" do
      warnings =
        dsl_warnings do
          defmodule Elixir.Expresso.OverlayDslTest.SetMismatch do
            use Expresso

            slide "mismatch" do
              text_box do
                at 1
                on 1, set: [x: 400, scale: "150%", rotate: 45]
              end
            end
          end
        end

      assert [{Expresso.OverlayDslTest.SetMismatch, messages}] = warnings
      assert [x, scale, rotate] = Enum.map(messages, fn {message, _location} -> message end)
      assert x =~ "deck -> slide -> mismatch: the set key `x` gives the value 400"
      assert scale =~ ~s(the set key `scale` gives the value "150%")
      assert rotate =~ ~s(the syntax "<angle>")
    end

    test "gives no warning for a property of the theme" do
      refute_dsl_warnings do
        defmodule Elixir.Expresso.OverlayDslTest.UsedProperties do
          use Expresso

          slide "used" do
            text_box do
              at 1
              on 1, state: :alert
              on 1, set: [x: "400px", y: "100px"]
            end
          end
        end
      end
    end
  end

  describe "the size verifier" do
    test "gives a warning for a slide of very many steps" do
      warnings =
        dsl_warnings do
          defmodule Elixir.Expresso.OverlayDslTest.BigSlide do
            use Expresso

            slide "typo" do
              text_box do
                at 1000
              end
            end
          end
        end

      assert [{Expresso.OverlayDslTest.BigSlide, [{message, _location}]}] = warnings
      assert message =~ "deck -> slide -> typo: the slide takes 1000 steps"
    end

    test "gives no warning for a slide with a steps option" do
      refute_dsl_warnings do
        defmodule Elixir.Expresso.OverlayDslTest.BigOnPurpose do
          use Expresso

          slide "on purpose" do
            steps 1000

            text_box do
              at 1000
            end
          end
        end
      end
    end
  end

  describe "a bad specification" do
    test "is an error at compile time, with the accepted forms" do
      source = """
      defmodule Expresso.OverlayDslTest.BadDeck do
        use Expresso

        slide do
          text_box do
            at "2-4"

            text_area do
              text "x"
            end
          end
        end
      end
      """

      error = assert_raise Spark.Error.DslError, fn -> Code.compile_string(source) end

      assert Exception.message(error) =~ "is not an overlay specification"
    end

    test "tells the author of a note at step 0 that step numbers start at 1" do
      source = """
      defmodule Expresso.OverlayDslTest.NoteAtStepZero do
        use Expresso

        slide "one" do
          heading "One"

          list do
            reveal true
            item "First"
          end

          note "The words before the first item", at: 0
        end
      end
      """

      error = assert_raise Spark.Error.DslError, fn -> Code.compile_string(source) end

      assert Exception.message(error) =~
               "invalid value for :at option: 0 is not valid in an overlay specification: " <>
                 "step numbers start at 1. To show an element or a note from the start"
    end
  end
end
