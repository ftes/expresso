defmodule Expresso.NpmAuditTest do
  use ExUnit.Case, async: true

  # Node runs Pele and Temml at render time, and `mix hex.audit` reads only Hex.
  # These tests make sure that each check runs `npm audit` too.

  test "package.json gives the script audit" do
    scripts = "package.json" |> File.read!() |> JSON.decode!() |> Map.fetch!("scripts")

    assert scripts["audit"] == "npm audit"
  end

  test "mix check runs the audit next to mix hex.audit" do
    {config, _binding} = Code.eval_file(".check.exs")
    names = config |> Keyword.fetch!(:tools) |> Enum.map(&elem(&1, 0))

    assert {:npm_audit, "npm run audit"} in config[:tools]

    assert Enum.find_index(names, &(&1 == :npm_audit)) ==
             Enum.find_index(names, &(&1 == :hex_audit)) + 1
  end

  test "the job presenter of the workflow runs the audit" do
    workflow = File.read!(".github/workflows/check.yml")
    [_before, presenter] = String.split(workflow, "\n  presenter:\n", parts: 2)
    [presenter | _jobs] = String.split(presenter, ~r/\n  \S/, parts: 2)

    assert presenter =~ "- if: ${{ !cancelled() }}\n        run: npm run audit\n"
  end

  test "the daily audit has a job for npm" do
    workflow = File.read!(".github/workflows/audit.yml")
    [_before, npm] = String.split(workflow, "\n  npm:\n", parts: 2)

    assert npm =~ "uses: actions/setup-node@"
    assert npm =~ ".tool-versions"
    assert npm =~ "run: npm audit\n"
  end
end
