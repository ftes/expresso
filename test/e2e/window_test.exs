defmodule Expresso.E2E.WindowTest do
  use Expresso.E2E, async: false

  @styles [:macos, :terminal, :plain]

  # The class of each element sets the six custom properties of the frame. The
  # deck has one slide for each style and each kind of element.
  defmodule ClassDeck do
    use Expresso

    css ~S"""
    .framed {
      --window-border: rgb(200, 0, 0);
      --window-radius: 2rem;
      --window-background: rgb(0, 200, 0);
      --window-bar-background: rgb(0, 0, 200);
      --window-shadow: rgb(200, 200, 0) 0px 0px 0px 4px;
      --window-bar: 4rem;
    }
    """

    for style <- [:macos, :terminal, :plain] do
      slide "code #{style}" do
        code "elixir", text: "IO.puts(1)", class: "framed", window: style
      end

      slide "image #{style}" do
        image "test/fixtures/dot.png", class: "framed", window: style
      end

      slide "embed #{style}" do
        embed "test/fixtures/page.html", title: "Page", class: "framed", window: style
      end
    end
  end

  # The frame of slide 1 has the default bar. The column of slide 2 sets the
  # height of the bar for the code element inside it.
  defmodule BarDeck do
    use Expresso

    css ".tall { --window-bar: 4rem; }"

    slide "default" do
      code "elixir", text: "IO.puts(1)", window: :macos
    end

    slide "column" do
      columns do
        column do
          class "tall"
          code "elixir", text: "IO.puts(1)", window: :macos
        end
      end
    end
  end

  # The computed style of the frame of each slide, and the size of its bar
  # and of its content. A slide has no boxes while it does not show, so
  # the script shows one slide at a time.
  defp frames(page) do
    js(page, """
    (() => {
      const slides = [...document.querySelectorAll(".screen section.slide")];
      const size = (element) => {
        const box = element.getBoundingClientRect();
        return { width: box.width, height: box.height };
      };
      return slides.map((slide) => {
        for (const other of slides) other.style.display = other === slide ? "flex" : "none";
        const frame = slide.querySelector(".window");
        const bar = frame.querySelector(".window-bar");
        const style = getComputedStyle(frame);
        return {
          title: slide.getAttribute("aria-label"),
          border: style.borderTopColor,
          radius: style.borderTopLeftRadius,
          background: style.backgroundColor,
          barBackground: getComputedStyle(bar).backgroundColor,
          shadow: style.boxShadow,
          bar: size(bar),
          content: size(bar.nextElementSibling)
        };
      });
    })()
    """)
  end

  test "the class of a code element, an image and an embed sets each property of the frame", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    frames = page |> open(render(ClassDeck, tmp_dir)) |> frames()
    assert length(frames) == 3 * length(@styles)

    for frame <- frames do
      assert %{
               "border" => "rgb(200, 0, 0)",
               "radius" => "96px",
               "background" => "rgb(0, 200, 0)",
               "barBackground" => "rgb(0, 0, 200)",
               "shadow" => "rgb(200, 200, 0) 0px 0px 0px 4px",
               "bar" => %{"height" => 192}
             } = frame
    end
  end

  # Under a bar of 4rem, the slide has too little height for a box with the
  # default width of 1024 pixels. The bar and the box then take the height of
  # the slide.
  test "an embed keeps its aspect ratio under a bar with a different height", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    frames = page |> open(render(ClassDeck, tmp_dir)) |> frames()
    embeds = Enum.filter(frames, &(&1["title"] =~ "embed"))
    assert length(embeds) == length(@styles)

    for %{"bar" => bar, "content" => box} <- embeds do
      assert_in_delta box["width"] / box["height"], 16 / 9, 0.01
      assert box["width"] < 1024
      assert_in_delta bar["height"] + box["height"], 720, 0.1
    end
  end

  test "the bar has its default height, and it takes the height that a column sets", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    [default, column] = page |> open(render(BarDeck, tmp_dir)) |> frames()

    # 1.1rem and 4rem, with 48 pixels for 1rem in this window.
    assert_in_delta default["bar"]["height"], 52.8, 0.1
    assert column["bar"]["height"] == 192
  end
end
