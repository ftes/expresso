defmodule Expresso.QrCodeElementTest do
  use ExUnit.Case, async: true

  import Expresso.Test.HTML

  alias Expresso.Builder
  alias Expresso.Element.QrCode

  doctest QrCode

  @address "https://rellen.github.io/expresso/"

  defp render(element),
    do: element |> one_slide() |> document() |> screen(".qr-code") |> Enum.to_list()

  # The dark modules of a path, as {x, y} pairs.
  defp modules(path) do
    for [x, y, w] <- Regex.scan(~r/M(\d+) (\d+)h(\d+)/, path, capture: :all_but_first),
        [x, y, w] = Enum.map([x, y, w], &String.to_integer/1),
        dx <- 0..(w - 1),
        do: {x + dx, y}
  end

  test "is a figure with one SVG, a light square and the path of the dark modules" do
    [figure] = render(Builder.qr_code(@address))
    {path, side} = QrCode.path(@address, :m)

    assert [svg] = figure |> LazyHTML.query("svg") |> Enum.to_list()
    assert LazyHTML.attribute(svg, "viewBox") == ["0 0 #{side} #{side}"]
    assert LazyHTML.attribute(svg, "role") == ["img"]
    assert LazyHTML.attribute(svg, "aria-label") == [@address]

    assert figure |> LazyHTML.query("rect.qr-background") |> LazyHTML.attribute("width") ==
             ["#{side}"]

    assert figure |> LazyHTML.query("path.qr-modules") |> LazyHTML.attribute("d") == [path]
    assert figure |> LazyHTML.filter(":not(:has(figcaption))") |> Enum.count() == 1
  end

  test "the path holds the modules of the matrix of EQRCode, inside a quiet zone of four modules" do
    {path, side} = QrCode.path(@address, :m)
    %EQRCode.Matrix{matrix: matrix} = EQRCode.encode(@address, :m)

    # EQRCode draws a quiet zone of two modules, and the element draws four.
    expected =
      for {row, y} <- matrix |> Tuple.to_list() |> Enum.with_index(2),
          {1, x} <- row |> Tuple.to_list() |> Enum.with_index(2),
          do: {x, y}

    assert side == tuple_size(matrix) + 4
    assert Enum.sort(modules(path)) == Enum.sort(expected)

    for {x, y} <- modules(path) do
      assert x >= 4 and y >= 4 and x < side - 4 and y < side - 4
    end
  end

  test "the label goes under the code, and the title replaces the text for a screen reader" do
    [figure] = render(Builder.qr_code(@address, label: "The slides", title: "The address"))

    assert figure |> LazyHTML.query("figcaption") |> LazyHTML.text() == "The slides"
    assert figure |> LazyHTML.query("svg") |> LazyHTML.attribute("aria-label") == ["The address"]
  end

  test "the size goes into --qr-size, and a percentage becomes a part of the width of the slide" do
    [figure] = render(Builder.qr_code(@address, size: "30%"))
    assert LazyHTML.attribute(figure, "style") == ["--qr-size: calc(30 * var(--vw))"]

    [figure] = render(Builder.qr_code(@address, size: "300px"))
    assert LazyHTML.attribute(figure, "style") == ["--qr-size: calc(300 * var(--px))"]
  end

  test "a higher level makes a code with more modules" do
    {_path, low} = QrCode.path(@address, :l)
    {_path, high} = QrCode.path(@address, :h)

    assert high > low
  end

  test "the compiler refuses a level that is not of the standard" do
    assert_raise ArgumentError, ~r/level/, fn ->
      Builder.qr_code(@address, level: :x)
    end
  end

  # EQRCode raises a MatchError or an ArgumentError for a text that is too long.
  defp encodes?(bytes, level) do
    match?(%EQRCode.Matrix{}, EQRCode.encode(String.duplicate("a", bytes), level))
  rescue
    _error in [MatchError, ArgumentError] -> false
  end

  test "the limit of each level is the largest text that EQRCode can encode" do
    for level <- QrCode.levels() do
      limit = QrCode.limit(level)

      assert encodes?(limit, level)
      refute encodes?(limit + 1, level)
    end
  end

  test "the compiler refuses a text that is longer than the limit of its level" do
    assert %QrCode{} = Builder.qr_code(String.duplicate("a", 2331))
    assert %QrCode{} = Builder.qr_code(String.duplicate("a", 2332), level: :l)

    assert_raise ArgumentError,
                 "qr_code: the text of a qr_code holds 2332 bytes, but a code at the level :m " <>
                   "holds 2331 bytes at most. Use a shorter text, or a lower level",
                 fn -> Builder.qr_code(String.duplicate("a", 2332)) end

    assert_raise ArgumentError, ~r/holds 1300 bytes, .* level :h holds 1273 bytes/, fn ->
      Builder.qr_code(String.duplicate("a", 1300), level: :h)
    end
  end

  test "the DSL entity refuses a text that is longer than the limit of its level" do
    source = """
    defmodule Expresso.QrCodeElementTest.LongDeck do
      use Expresso

      slide do
        qr_code "#{String.duplicate("a", 1664)}", level: :q
      end
    end
    """

    error = assert_raise Spark.Error.DslError, fn -> Code.compile_string(source) end
    assert Exception.message(error) =~ "a code at the level :q holds 1663 bytes at most"
  end

  test "the overlay options apply to the code" do
    [figure] = render(Builder.qr_code(@address, at: [from: 2], class: "big"))

    assert LazyHTML.attribute(figure, "class") == ["qr-code big"]
    assert LazyHTML.attribute(figure, "data-on") == ["2"]
  end
end
