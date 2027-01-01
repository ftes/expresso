defmodule Expresso.Presenter.NpmTestScriptTest do
  use ExUnit.Case, async: true

  # A test that never settles must not stop `npm test`. `--test-timeout` fails
  # it, and `--test-force-exit` ends the run when a timer stays active.
  test "npm test fails a test that does not end, and then exits" do
    script =
      "package.json" |> File.read!() |> JSON.decode!() |> get_in(["scripts", "test"])

    assert [_, limit] = Regex.run(~r/--test-timeout=(\d+)/, script)
    assert String.to_integer(limit) in 1..60_000
    assert script =~ "--test-force-exit"
  end
end
