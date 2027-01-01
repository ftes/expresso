defmodule Expresso.TimeVerifierTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias Expresso.Builder
  alias Expresso.TimeVerifier

  # The standard error that a deck of two slides writes at compile time. The
  # second slide has two steps.
  defp compile(name, duration, times) do
    capture_io(:stderr, fn ->
      Code.compile_quoted(
        quote do
          defmodule unquote(Module.concat(__MODULE__, name)) do
            use Expresso

            duration unquote(duration)

            slide "one" do
              time unquote(hd(times))
            end

            slide "two" do
              steps 2
              time unquote(List.last(times))
            end
          end
        end
      )
    end)
  end

  test "times that are longer than the duration compile with a warning" do
    output = compile(Long, 1, [30_000, 20_000])

    assert output =~ "the time options of the slides give 70000 ms in total"
    assert output =~ "the duration option gives 60000 ms"
    assert [_one, _two] = Expresso.parse(Module.concat(__MODULE__, Long)).slides
  end

  # The standard error of the VM is shared by the tests that run at the same
  # time, so this test asks the verifier for its result.
  test "times that fill the duration, and shorter times, compile with no warning" do
    for {name, times} <- [{Full, [20_000, 20_000]}, {Short, [10_000, 10_000]}] do
      compile(name, 1, times)

      assert TimeVerifier.verify(Module.concat(__MODULE__, name).spark_dsl_config()) == :ok
    end
  end

  test "a deck of the builder gives the same warning" do
    output =
      capture_io(:stderr, fn ->
        Builder.deck([Builder.slide("one", time: 90_000)], duration: 1)
      end)

    assert output =~ "the time options of the slides give 90000 ms in total"
  end

  test "a deck with no duration, and a long time on a hidden slide, give no warning" do
    output =
      capture_io(:stderr, fn ->
        Builder.deck([Builder.slide("no duration", time: 90_000)])

        Builder.deck([Builder.slide("shown"), Builder.slide("spare", time: 90_000, hidden: true)],
          duration: 1
        )
      end)

    refute output =~ "the time options of the slides"
  end
end
