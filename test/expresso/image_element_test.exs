defmodule Expresso.Element.ImageTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import Expresso.Test.HTML

  alias Expresso.Builder
  alias Expresso.Element.Image
  alias Expresso.Overlay
  alias Expresso.Test.CSS

  @png "test/fixtures/dot.png"

  # The end of a length whose unit has a custom property in the style sheet.
  @slide_unit ~r/[\d.](px|vw|s?vh)\s*\z/

  defmodule ImageDeck do
    use Expresso

    name "image deck"

    slide "picture" do
      image "test/fixtures/dot.png", alt: "a red dot"
    end

    slide "wide" do
      image "test/fixtures/dot.png" do
        alt "a wide dot"
        width "60vw"
      end
    end

    slide "steps" do
      auto_reveal true

      image "test/fixtures/dot.png"

      text_box do
        image "test/fixtures/dot.png" do
          at 2
          on 2, state: :alert
        end
      end
    end
  end

  describe "Expresso.Builder.image/2" do
    test "makes an image with a path" do
      assert %Image{src: @png, alt: nil, width: nil} = Builder.image(@png)
      assert Builder.image(@png, alt: "a dot").alt == "a dot"
      assert Builder.image(@png, alt: "a dot", width: "60vw").width == "60vw"
    end
  end

  describe "the DSL entity" do
    test "takes the path as its first argument" do
      [slide, _, _] = Expresso.parse(ImageDeck).slides

      assert [%Image{src: @png, alt: "a red dot"}] = slide.elements
    end

    test "goes at the level of the slide and inside a text box" do
      [_, _, slide] = Expresso.parse(ImageDeck).slides

      assert [%Image{}, %{elements: [%Image{}]}] = slide.elements
    end

    test "takes the at option and the on entity" do
      [_, _, slide] = Expresso.parse(ImageDeck).slides
      [_, %{elements: [image]}] = slide.elements

      assert %Image{at: %Overlay{pairs: [{2, 2}]}, steps: [2]} = image
      assert [%{state: :alert, steps: [2]}] = image.on
    end

    test "takes the implicit specification of auto_reveal" do
      [_, _, slide] = Expresso.parse(ImageDeck).slides
      [image, _] = slide.elements

      assert image.steps == [1, 2]
    end
  end

  describe "render/1" do
    setup do
      {:ok, document: document(ImageDeck)}
    end

    test "writes an img element with the bytes of the file", %{document: document} do
      ["data:image/png;base64," <> encoded] =
        document |> LazyHTML.query("#slide-1 .image img") |> LazyHTML.attribute("src")

      assert Base.decode64!(encoded) == File.read!(@png)
    end

    test "writes the alt option", %{document: document} do
      assert document |> LazyHTML.query("#slide-1 .image img") |> LazyHTML.attribute("alt") ==
               ["a red dot"]
    end

    test "writes an empty alt attribute for an image with no alt option", %{document: document} do
      assert document |> LazyHTML.query("#slide-3 .image img") |> LazyHTML.attribute("alt") ==
               ["", ""]
    end

    test "writes the width option as a custom property on the root tag", %{document: document} do
      assert document |> LazyHTML.query("#slide-2 .image") |> LazyHTML.attribute("style") ==
               ["--image-width: calc(60 * var(--vw))"]
    end

    test "writes no style attribute for an image with no width option", %{document: document} do
      assert count(document, "#slide-1 .image:not([style])") == 1
    end

    # The speaker view sets `--vw` from the size of the present window, so the
    # width is the same part of the slide in the two windows.
    test "writes a percentage width as a part of the width of the slide" do
      assert custom_property("60%") == "calc(60 * var(--vw))"
      assert custom_property("calc(50% + 10px)") == "calc(50% + 10px)"
    end

    property "writes a percentage width as the same number of the unit of the slide" do
      check all number <- CSS.number(),
                head <- CSS.space(),
                gap <- CSS.space(),
                tail <- CSS.space() do
        assert custom_property(head <> number <> gap <> "%" <> tail) ==
                 "calc(#{number} * var(--vw))"
      end
    end

    property "writes a width in vw, vh or svh as the same number of the unit of the slide" do
      check all number <- CSS.number(),
                unit <- member_of(["vw", "vh", "svh"]),
                head <- CSS.space(),
                tail <- CSS.space() do
        assert custom_property(head <> number <> unit <> tail) ==
                 "calc(#{number} * var(--#{unit}))"
      end
    end

    # A length in pixels follows the scale of the slide in a small window.
    test "writes a width in pixels as a number of the pixel of the slide" do
      assert custom_property("900px") == "calc(900 * var(--px))"
      assert custom_property("12rem") == "12rem"
    end

    property "writes a width in pixels as the same number of the pixel of the slide" do
      check all number <- CSS.number(),
                head <- CSS.space(),
                tail <- CSS.space() do
        assert custom_property(head <> number <> "px" <> tail) == "calc(#{number} * var(--px))"
      end
    end

    property "writes a width of another form without a change" do
      check all width <- filter(CSS.other_width(), &(not (&1 =~ @slide_unit))),
                head <- CSS.space(),
                tail <- CSS.space() do
        assert custom_property(head <> width <> tail) == head <> width <> tail
      end
    end

    # The DSL takes each string, and a width that is not CSS must also stay the
    # same. A string with no percent sign and no unit is not one length.
    property "writes a value that is not CSS without a change" do
      check all width <-
                  filter(
                    string(:printable),
                    &(not String.contains?(&1, "%") and not (&1 =~ @slide_unit))
                  ) do
        assert custom_property(width) == width
      end
    end

    property "writes a width one time only" do
      check all width <- CSS.width() do
        value = custom_property(width)

        assert custom_property(value) == value
      end
    end

    test "escapes a width that holds a quotation mark" do
      image = %Image{src: @png, width: ~s(60vw" onload="x)}

      assert %{overlay: [{"style", style}]} = Image.get_assigns(image)
      assert style == ~s(--image-width: 60vw" onload="x)

      html = Image.render(%{src: "x", alt: "", goto: nil, overlay: [{"style", style}]})
      refute Phoenix.HTML.safe_to_string(html) =~ ~s(onload=")
    end

    test "writes the overlay attributes on the root tag", %{document: document} do
      [_, nested] = document |> LazyHTML.query("#slide-3 .image") |> Enum.to_list()

      assert LazyHTML.attribute(nested, "data-on") == ["2"]
      assert LazyHTML.attribute(nested, "data-el") == ["s3-e3"]
    end

    test "raises for a file that it cannot read" do
      source = """
      defmodule Expresso.Element.ImageTest.MissingDeck do
        use Expresso

        slide do
          image "no/such/file.png"
        end
      end
      """

      [{module, _}] = Code.compile_string(source)

      assert_raise ArgumentError, ~r/cannot read the image "no\/such\/file.png"/, fn ->
        document(module)
      end
    end
  end

  # The value of the custom property `--image-width` for one width option.
  defp custom_property(width) do
    assigns = Image.get_assigns(%Image{src: @png, width: width})

    %{overlay: [{"style", "--image-width: " <> value}]} = assigns

    value
  end
end
