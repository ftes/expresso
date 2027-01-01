defmodule Expresso.FormatterTest do
  use ExUnit.Case, async: true

  # `mix format` puts parentheses around a call that is not in the list of
  # `.formatter.exs`. A project with `import_deps: [:expresso]` gets the same
  # list. These tests read the calls from the extensions, so an option or an
  # entity with no entry makes a test fail.

  @extensions [Expresso.Extension, Expresso.Presenter.Extension]
  @command "mix spark.formatter --extensions #{Enum.map_join(@extensions, ",", &inspect/1)}"

  setup_all do
    {config, _binding} = Code.eval_file(".formatter.exs")
    %{config: config, list: Keyword.fetch!(config, :locals_without_parens)}
  end

  test "the list has an entry for each call of the DSLs", %{list: list} do
    missing = calls() -- list

    assert missing == [],
           ".formatter.exs has no entry for #{names(missing)}. Run this command:\n\n    #{@command}"
  end

  test "the list has no entry that is not a call of a DSL", %{list: list} do
    unknown = list -- calls()

    assert unknown == [],
           "No DSL has the calls #{names(unknown)} of .formatter.exs. Run this command:\n\n    #{@command}"
  end

  test "a project that imports the configuration gets the same list", context do
    assert context.config[:export][:locals_without_parens] == context.list
  end

  defp calls do
    @extensions
    |> Enum.flat_map(& &1.sections())
    |> Enum.flat_map(&section_calls/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp section_calls(section) do
    options(section.schema) ++
      Enum.flat_map(section.entities, &entity_calls/1) ++
      Enum.flat_map(section.sections, &section_calls/1)
  end

  # A call of an entity has its arguments, with or without the optional ones,
  # and then a keyword list or no keyword list. A required argument is not an
  # option of the `do` block.
  defp entity_calls(entity) do
    required = Enum.filter(entity.args, &is_atom/1)
    arities = length(required)..(length(entity.args) + 1)
    nested = entity.entities |> Keyword.values() |> List.flatten()

    Enum.map(arities, &{entity.name, &1}) ++
      options(Keyword.drop(entity.schema, required)) ++
      Enum.flat_map(nested, &entity_calls/1)
  end

  defp options(schema), do: Enum.map(schema, fn {name, _option} -> {name, 1} end)

  defp names(calls), do: Enum.map_join(calls, ", ", fn {name, arity} -> "#{name}: #{arity}" end)
end
