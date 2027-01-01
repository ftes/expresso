defmodule Expresso.PresenterBundleSizeTest do
  use ExUnit.Case, async: true

  # The renderer reads this file at compile time and puts it in each deck.
  @bundle "./priv/static/presenter.js"
  @budget 65_536

  test "the presenter bundle is not larger than its budget" do
    size = @bundle |> File.read!() |> byte_size()

    assert size <= @budget,
           "The presenter bundle is #{size} bytes. The budget is #{@budget} bytes. " <>
             "Each deck holds the bundle inline. To raise the budget, change @budget " <>
             "in this test and give the reason in the pull request. " <>
             "See the section \"Size of the bundle\" in docs/development/presenter-script.md."
  end
end
