defmodule Expresso.ScaleOptionTest do
  use ExUnit.Case, async: true

  alias Expresso.Builder

  # The `scale` option of a deck. `scale :fit` puts `data-scale="fit"` on the
  # `html` element, and the rules of the style sheet read the attribute.
  # `test/e2e/scale_option_test.exs` measures the result in a browser.

  defp html(opts), do: [Builder.slide("one")] |> Builder.deck(opts) |> Expresso.Deck.render()

  defp attributes(html) do
    [attributes] = Regex.run(~r/<html([^>]*)>/, html, capture: :all_but_first)
    attributes
  end

  test "scale :fit marks the html element of the document" do
    assert attributes(html(scale: :fit)) =~ ~s(data-scale="fit")
  end

  test "a deck with no scale option gives the same document as scale :limit" do
    document = html([])

    refute attributes(document) =~ "data-scale"
    assert html(scale: :limit) == document
  end

  test "the DSL takes the option, and a deck without it has no such key" do
    defmodule FitDeck do
      use Expresso

      scale :fit

      slide "one" do
        heading "One"
      end
    end

    assert Expresso.parse(FitDeck).metadata.scale == :fit
    refute Map.has_key?(Builder.deck([]).metadata, :scale)
  end

  test "the compiler refuses a different value" do
    for value <- [:fill, "fit", 1.5, true] do
      assert_raise ArgumentError, ~r/scale.*:limit, :fit/s, fn ->
        Builder.deck([], scale: value)
      end
    end
  end
end
