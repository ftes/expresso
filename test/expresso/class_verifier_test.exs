defmodule Expresso.ClassVerifierTest do
  # The tests of a location change a compiler option of the VM.
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO
  import Spark.Test, only: [dsl_warnings: 1, refute_dsl_warnings: 1]

  alias Expresso.Builder
  alias Expresso.ClassVerifier
  alias Expresso.Element
  alias Expresso.Extension
  alias Expresso.Test.DeckFiles
  alias Expresso.Theme

  doctest ClassVerifier

  # The entities of the DSL below an entity, and the entity itself.
  defp entities(entity),
    do: [
      entity | entity.entities |> Keyword.values() |> List.flatten() |> Enum.flat_map(&entities/1)
    ]

  defp entities do
    Extension.sections() |> Enum.flat_map(& &1.entities) |> Enum.flat_map(&entities/1)
  end

  # The name of each entity that takes the class option.
  defp with_class do
    for entity <- entities(),
        Keyword.has_key?(entity.schema, :class),
        uniq: true,
        do: to_string(entity.name)
  end

  # Spark keeps the location of an option only with this compiler option, and
  # `mix test` sets it to false.
  setup do
    previous = Code.get_compiler_option(:debug_info)
    Code.put_compiler_option(:debug_info, true)
    on_exit(fn -> Code.put_compiler_option(:debug_info, previous) end)
  end

  # The line of this file at the location of a warning.
  defp source(anno) do
    assert Path.basename(:erl_anno.file(anno)) == Path.basename(__ENV__.file)

    __ENV__.file
    |> File.read!()
    |> String.split("\n")
    |> Enum.at(:erl_anno.line(anno) - 1)
    |> String.trim()
  end

  # The name of the element and the class in the text of a warning.
  defp named({message, _anno}),
    do: Regex.run(~r/: the (\w+) has the class "([\w-]+)"/, message, capture: :all_but_first)

  test "a slide with a class of the theme gets a warning at the line of the option" do
    warnings =
      dsl_warnings do
        defmodule Elixir.Expresso.ClassVerifierTest.Sources do
          use Expresso

          slide "one" do
            class "dense"
          end

          slide "sources" do
            heading "Sources"
            class "sources"
          end
        end
      end

    assert [{Expresso.ClassVerifierTest.Sources, [{message, anno}]}] = warnings

    assert message ==
             ~s(deck -> slide -> sources: the slide has the class "sources", and the theme has ) <>
               ~s(rules for that class. Use a different name, such as "my-sources")

    assert source(anno) == ~s(class "sources")
  end

  test "a class with a name that the theme does not use gets no warning" do
    refute_dsl_warnings do
      defmodule Elixir.Expresso.ClassVerifierTest.Dense do
        use Expresso

        css ".dense { color: red; }"

        slide "one" do
          class "dense my-sources"
          text_area(text: "a", class: "quiet")
        end
      end
    end
  end

  test "an option with more than one name gets a warning for each name of the theme" do
    warnings =
      dsl_warnings do
        defmodule Elixir.Expresso.ClassVerifierTest.Names do
          use Expresso

          slide do
            text_area(text: "a", class: "callout wide note")
          end
        end
      end

    assert [{_module, [{first, _first}, {second, _second}]}] = warnings
    assert first =~ ~s(deck -> slide: the text_area has the class "callout")
    assert second =~ ~s(deck -> slide: the text_area has the class "note")
    assert second =~ ~s("my-note")
  end

  test "each entity that takes the class option gets a warning at its line" do
    warnings =
      dsl_warnings do
        defmodule Elixir.Expresso.ClassVerifierTest.Each do
          use Expresso

          slide "each" do
            section "Each"
            class "note"

            text_box do
              class "note"
              text_area(text: "a", class: "note")
              image "test/fixtures/dot.png", alt: "A dot", class: "note"
              spacer(class: "note")
              qr_code "https://example.com/", class: "note"
              icon("rocket", class: "note")
            end

            list do
              class "note"
              item "One", class: "note"
            end

            table do
              class "note"
              row ["a", "b"], class: "note"
            end

            columns do
              class "note"

              column do
                class "note"
                quotation "Less is more.", class: "note"
                code "elixir", text: "a = 1", class: "note"
                math "<math><mi>x</mi></math>", class: "note"
                stat 12, label: "orders", class: "note"
              end
            end

            callout :tip do
              class "note"
              diagram "test/fixtures/flow.svg", class: "note"
            end

            toc class: "note"
            footnote "A source", class: "note"
            shape :rect, x: "1%", y: "1%", width: "9%", height: "9%", class: "note"
          end

          slide "media" do
            embed "https://example.com/",
              title: "a",
              fallback: "test/fixtures/dot.png",
              class: "note"

            video "test/fixtures/clip.webm",
              title: "a",
              poster: "test/fixtures/dot.png",
              class: "note"

            audio "test/fixtures/chime.wav", title: "a", class: "note"
          end

          slide "data" do
            chart :scatter do
              title "a"
              class "note"

              series "A" do
                class "note"
                point "a", x: 1, y: 1, class: "note"
              end
            end

            tree do
              title "a"
              class "note"

              node "A" do
                node "B", class: "note"
              end
            end
          end
        end
      end

    assert [{_module, warnings}] = warnings

    names = for warning <- warnings, [name, "note"] = named(warning), do: name
    assert Enum.sort(names) == Enum.sort(with_class())

    for {{_message, anno}, name} <- Enum.zip(warnings, names) do
      assert source(anno) =~ ~r/^(class "note"|#{name}\b.*)$/
    end

    assert length(Enum.uniq_by(warnings, fn {_message, anno} -> :erl_anno.line(anno) end)) ==
             length(warnings)
  end

  test "a class in a frame, on a node of a sankey and in a chart with stages gets one warning" do
    warnings =
      dsl_warnings do
        defmodule Elixir.Expresso.ClassVerifierTest.Frames do
          use Expresso

          slide "frames" do
            chart :bar do
              title "a"
              categories ["x"]

              frame "2024" do
                series "A", [1], class: "note"
              end

              frame "2025" do
                series "A", [2]
              end
            end

            tree do
              title "a"

              frame "Before" do
                node "A", class: "row"
              end

              frame "After" do
                node "A", class: "item"
              end
            end

            chart :sankey do
              title "a"
              flow "x", "y", 1
              flow "x", "z", 2
              node "y", class: "list"
            end

            chart :sankey do
              title "a"
              reveal true
              categories [["x", "y"], ["y", "z"]]
              series "A", [2, 1], class: "code"
            end
          end
        end
      end

    assert [{_module, warnings}] = warnings

    assert Enum.map(warnings, fn {_message, anno} = warning ->
             {named(warning), source(anno)}
           end) == [
             {["series", "note"], ~s(series "A", [1], class: "note")},
             {["node", "row"], ~s(node "A", class: "row")},
             {["node", "item"], ~s(node "A", class: "item")},
             {["node", "list"], ~s(node "y", class: "list")},
             {["series", "code"], "chart :sankey do"}
           ]
  end

  test "a deck of the builder gives the same warning" do
    output =
      capture_io(:stderr, fn ->
        Builder.deck([
          Builder.slide("one", elements: [Builder.text_area(text: "a", class: "note")])
        ])
      end)

    assert output =~ ~s(deck -> slide -> one: the text_area has the class "note")
  end

  test "each example deck gives no warning" do
    for path <- Path.wildcard("examples/**/*.exs") do
      {:ok, deck} = path |> DeckFiles.eval() |> Expresso.to_deck()
      assert ClassVerifier.messages(deck.slides) == [], path
    end
  end

  describe "the documents" do
    @pages ["README.md", "usage-rules.md" | Path.wildcard("docs/**/*.md")]

    # The names in the class option of each entity in a block of Elixir code. A
    # tag of Temple, such as `div class: "slide-main"`, is not an entity.
    defp names(code) do
      entities = Enum.map(entities(), & &1.name)

      case Code.string_to_quoted(code) do
        {:ok, quoted} ->
          quoted
          |> Macro.prewalker()
          |> Enum.flat_map(&class(&1, entities))
          |> Enum.flat_map(&String.split/1)

        {:error, _reason} ->
          []
      end
    end

    defp class({:class, _meta, [value]}, _entities) when is_binary(value), do: [value]

    defp class({name, _meta, args}, entities) when is_list(args) do
      if name in entities,
        do:
          for(opts <- args, is_list(opts), {:class, value} <- opts, is_binary(value), do: value),
        else: []
    end

    defp class(_quoted, _entities), do: []

    test "names/1 reads the option of an entity, and not the attribute of a tag" do
      assert names(~s(slide "a" do\n  class "b c"\n  item "d", class: "e"\nend)) == ~w(b c e)
      assert names(~s(div class: "slide-main" do\nend)) == []
    end

    test "each code block uses names that the theme does not use" do
      for page <- @pages,
          [code] <-
            Regex.scan(~r/```elixir\n(.*?)```/s, File.read!(page), capture: :all_but_first),
          name <- names(code) do
        refute name in Theme.classes(), "#{page} gives the class #{inspect(name)}"
      end
    end

    test "each example of a free name on the reference page is free" do
      page = File.read!("docs/reference/class-option.md")

      [names] =
        Regex.run(~r/Use names that the theme does not use, such as (.*?)\./s, page,
          capture: :all_but_first
        )

      names = ~r/`([^`]+)`/ |> Regex.scan(names, capture: :all_but_first) |> List.flatten()

      assert length(names) > 1
      for name <- names, do: refute(name in Theme.classes(), name)
      assert {:ok, _names} = names |> Enum.join(" ") |> Element.class()
    end
  end
end
