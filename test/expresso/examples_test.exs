defmodule Expresso.ExamplesTest do
  use ExUnit.Case, async: true

  import Expresso.Test.HTML

  alias Expresso.Test.DeckFiles
  alias Mix.Tasks.Expresso.Gifs

  # The pages that show the examples of the guides and their GIFs.
  @guides Path.wildcard("docs/{how-to,reference}/*.md")
  @media "https://raw.githubusercontent.com/rellen/expresso/media/"

  defp guides, do: Enum.map_join(@guides, "\n", &File.read!/1)

  defp of(page), do: Enum.filter(Gifs.examples(), &(&1.page == page))

  # The files of the media branch that a text shows.
  defp shown(text) do
    ~r{#{Regex.escape(@media)}([\w-]+\.(?:gif|png))}
    |> Regex.scan(text, capture: :all_but_first)
    |> List.flatten()
    |> Enum.uniq()
    |> Enum.sort()
  end

  test "each example deck gives a deck" do
    for deck <- Gifs.examples() |> Enum.map(& &1.deck) |> Enum.uniq() do
      assert {:ok, %Expresso.Deck{}} = deck |> DeckFiles.eval() |> Expresso.to_deck(), deck
    end
  end

  test "each example deck is in a directory of the examples, and the list holds each one" do
    listed = Gifs.examples() |> Enum.map(& &1.deck) |> Enum.uniq() |> Enum.sort()

    assert listed == Enum.sort(Path.wildcard("examples/{animations,presenter,themes}/*.exs"))
  end

  test "each example of the guides is in examples/animations, and each of the presenter pages in examples/presenter" do
    for example <- of(:guides), do: assert(example.deck =~ ~r{^examples/animations/})
    for example <- of(:presenter), do: assert(example.deck =~ ~r{^examples/presenter/})
    for example <- of(:themes), do: assert(example.deck =~ ~r{^examples/themes/})
  end

  test "each built-in theme has a still, and the theme option shows each one" do
    themes = Enum.map(of(:themes), & &1.theme)
    shown = shown(File.read!("docs/reference/theme-option.md"))

    assert Enum.sort(themes) == Expresso.Palette.Builtin.names()
    assert shown == of(:themes) |> Enum.flat_map(&Gifs.files/1) |> Enum.sort()
  end

  test "a how-to guide shows the code of each example deck of the guides, as it is in the file" do
    how_to = Enum.map_join(Path.wildcard("docs/how-to/*.md"), "\n", &File.read!/1)

    for example <- of(:guides) do
      code = example.deck |> File.read!() |> String.trim_trailing()
      assert how_to =~ "```elixir\n" <> code <> "\n```", example.deck
    end
  end

  test "each how-to guide shows the GIF or the still of an example deck" do
    for guide <- Path.wildcard("docs/how-to/*.md") do
      assert shown(File.read!(guide)) != [], "#{guide} shows no example. Add one."
    end
  end

  test "the guides show each file of the guides, the presenter and the themes, and no file that the task does not record" do
    files = Enum.flat_map(of(:guides) ++ of(:presenter) ++ of(:themes), &Gifs.files/1)

    assert shown(guides()) == Enum.sort(files)
  end

  test "the README shows no file that the task does not record" do
    all = Gifs.examples() |> Enum.flat_map(&Gifs.files/1)

    assert shown(File.read!("README.md")) -- all == []
  end

  test "an example has the dark color scheme exactly when its deck has no theme of its own" do
    for example <- Gifs.examples(), example.page != :themes do
      {:ok, deck} = example.deck |> DeckFiles.eval() |> Expresso.to_deck()
      own = deck.metadata[:theme] not in [nil, :default]

      assert own != :dark in example.schemes, example.name

      if not own,
        do: assert(example.theme == [dark: :rose_pine_moon, light: :rose_pine_dawn])
    end
  end

  test "a page shows each example with two color schemes in a picture with both files" do
    two = Gifs.examples() |> Enum.filter(&(:dark in &1.schemes))

    picture = fn light, dark ->
      ~r{<picture>\n  <source media="\(prefers-color-scheme: dark\)" srcset="#{Regex.escape(@media <> dark)}">\n  <img alt="[^"]+" src="#{Regex.escape(@media <> light)}">\n</picture>}
    end

    for text <- [guides(), File.read!("README.md")], example <- two do
      [light, dark] = Gifs.files(example)
      uses = text |> String.split(@media <> light) |> length() |> Kernel.-(1)
      pictures = picture.(light, dark) |> Regex.scan(text) |> length()

      assert uses == pictures, "#{light}: each use must be the img of a picture with #{dark}"
    end
  end

  test "the talk about Line 4 renders each of its slides" do
    assert {:ok, deck} = "examples/line4/line4.exs" |> DeckFiles.eval() |> Expresso.to_deck()

    document = document(deck)

    assert count(document, "section.slide") == length(deck.slides)
    assert count(document, ".screen .diagram") == 6
  end

  # The copy differs from its source in iso-factories only in the path of the
  # page, and the code slides find their lines in that page by text.
  test "the talk about Line 4 shows the code of its copy of the page" do
    assert {:ok, deck} = "examples/line4/line4.exs" |> DeckFiles.eval() |> Expresso.to_deck()

    [code] =
      for slide <- deck.slides,
          slide.name == "resHit",
          element <- slide.elements,
          is_struct(element, Expresso.Element.Code),
          do: element

    assert code.text =~ ~r/\A  function resHit\(m, b, m2\) \{/
    assert code.text =~ ~r/    return hit;\n  \}\z/
  end

  test "each guide is an extra of ExDoc" do
    extras = Mix.Project.config()[:docs][:extras]

    for guide <- @guides, do: assert(guide in extras, guide)
  end
end
