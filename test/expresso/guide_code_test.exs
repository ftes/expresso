defmodule Expresso.GuideCodeTest do
  use ExUnit.Case, async: true

  import Expresso.Test.HTML

  alias Expresso.Test.DeckFiles

  # The Elixir code blocks of a page, in order.
  defp blocks(page) do
    for [code] <- Regex.scan(~r/```elixir\n(.*?)```/s, File.read!(page), capture: :all_but_first),
        do: code
  end

  defp deck(code) do
    {value, _bindings} = Code.eval_string(code)
    assert {:ok, %Expresso.Deck{} = deck} = Expresso.to_deck(value)
    deck
  end

  # The first code block is the example deck `talk_from_data.exs`, so the test
  # reads the deck of that file, as `ExamplesTest` does.
  test "each code block of the guide to a deck from data makes the same deck" do
    file = "examples/animations/talk_from_data.exs"
    [code, builder_code] = blocks("docs/how-to/make-a-deck-from-data.md")
    assert code == File.read!(file)

    {:ok, dsl} = file |> DeckFiles.eval() |> Expresso.to_deck()
    builder = deck(builder_code)

    assert Expresso.Deck.render(dsl) == Expresso.Deck.render(builder)
    assert Enum.map(dsl.slides, & &1.metadata.max_step) == [3, 3]
  end

  test "the code blocks of the template option make a deck with the templates" do
    deck = "docs/reference/template-option.md" |> blocks() |> Enum.join("\n") |> deck()
    document = document(deck)

    assert texts(document, ".screen .my-header") ==
             ["Part 1", "my deck"]

    assert texts(document, ".screen .my-slide h2") == ["Hello"]
    assert count(document, ".screen .my-slide") == 1
  end

  test "the code block of the theme option makes a deck with the colors of Dracula" do
    [code] = blocks("docs/reference/theme-option.md")

    assert deck(code).metadata.theme == :dracula
  end

  test "the table of the theme option holds each built-in theme, with its change and its dim opacities" do
    text = File.read!("docs/reference/theme-option.md")

    for name <- Expresso.Palette.Builtin.names(),
        palette = Expresso.Palette.Builtin.fetch!(name) do
      change = :erlang.float_to_binary(palette.change, decimals: 2)

      row =
        ~r/^\| `#{inspect(name)}` \| [^|]+ \| #{palette.variant} \| #{change} \| #{elem(palette.dimmed.text, 0)} \| #{elem(palette.dimmed.code_comment, 0)} \|$/m

      assert Regex.match?(row, text), "the row of #{inspect(name)}"
    end
  end

  test "the example of Expresso.Builder in the overlay options makes four steps" do
    [code] =
      "docs/reference/overlay-options.md" |> blocks() |> Enum.filter(&(&1 =~ "Expresso.Builder"))

    assert [%{metadata: %{max_step: 4}}] = deck(code).slides
  end

  test "the slide of the guide to notes gives the words before the first item their own step" do
    [_first, code] = blocks("docs/how-to/write-notes-for-the-speaker.md")

    [slide] =
      deck("""
      defmodule Expresso.GuideCodeTest.NoteBeforeTheFirstItem do
        use Expresso
        #{code}
      end

      Expresso.GuideCodeTest.NoteBeforeTheFirstItem
      """).slides

    assert Expresso.Overlay.Render.first_step(slide) == 1
    assert slide.metadata.max_step == 4
    assert Enum.map(Expresso.Element.Note.of_slide(slide), & &1.steps) == [[1], [2]]

    assert [[2, 3, 4], [3, 4], [4]] =
             for(
               %Expresso.Element.Item{steps: steps} <-
                 Expresso.Element.Tree.descendants(slide.elements),
               do: steps
             )
  end

  @tag :tmp_dir
  test "the deck of the guide to code from the project of the deck renders from another directory",
       %{tmp_dir: tmp_dir} do
    [code] =
      "docs/how-to/show-code.md"
      |> blocks()
      |> Enum.filter(&(&1 =~ "__DIR__" and &1 =~ "MyTalk.Deck"))

    lines = Enum.map_join(1..60, &"# line #{&1}\n")
    File.mkdir_p!(Path.join(tmp_dir, "talk"))
    File.mkdir_p!(Path.join(tmp_dir, "lib/my_app"))
    File.write!(Path.join(tmp_dir, "lib/my_app/server.ex"), lines)
    File.write!(Path.join(tmp_dir, "talk/deck.exs"), code)

    assert {:ok, html} = Expresso.render_file(Path.join(tmp_dir, "talk/deck.exs"))
    assert html =~ "# line 40"
    assert html =~ "# line 58"
    refute html =~ "# line 59"
  end

  test "the warnings of the guide to colors of your own come from its map, and its deck takes each color" do
    text = File.read!("docs/how-to/use-colors-of-your-own.md")
    [map] = Regex.run(~r/theme (%\{.*?\})\n   ```/s, text, capture: :all_but_first)
    {start, _bindings} = Code.eval_string(map)

    output =
      ExUnit.CaptureIO.capture_io(:stderr, fn ->
        Expresso.Builder.deck([Expresso.Builder.slide("one")], theme: start)
      end)

    [warnings] = Regex.run(~r/```text\n(.*?)\n```/s, text, capture: :all_but_first)
    for line <- String.split(warnings, "\n"), do: assert(output =~ line <> "\n", line)

    {:ok, deck} = "examples/animations/theme_map.exs" |> DeckFiles.eval() |> Expresso.to_deck()
    fixed = Map.merge(start, start |> Expresso.Palette.of() |> Expresso.Palette.suggestions())

    assert deck.metadata.theme == fixed
    assert fixed |> Expresso.Palette.of() |> Expresso.Palette.problems() == []
  end
end
