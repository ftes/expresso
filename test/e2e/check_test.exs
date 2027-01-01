defmodule Expresso.E2E.CheckTest do
  # The check starts its own headless browser, so the module does not use the
  # Playwright of `Expresso.E2E`. The tag puts it with the browser tests.
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO
  import ExUnit.CaptureLog

  @moduletag :e2e
  @moduletag :tmp_dir
  @moduletag timeout: 300_000

  # The CI job installs the headless shell of Playwright, and the runner can
  # have a different browser on the PATH. Without EXPRESSO_CHROMIUM, the tests
  # use that headless shell, as the other browser tests do.
  setup_all do
    shell = Expresso.Check.Browser.playwright()

    if System.get_env("EXPRESSO_CHROMIUM") == nil and shell != nil do
      System.put_env("EXPRESSO_CHROMIUM", shell)
      on_exit(fn -> System.delete_env("EXPRESSO_CHROMIUM") end)
    end

    :ok
  end

  # Slide 2 holds a line of code that is too long for its box, at step 2.
  # Slide 3 holds text with a low contrast, from the `css` option. The text of
  # the deck holds `</script>`, so the result of the page must escape it.
  @deck """
  defmodule CheckDeck do
    use Expresso

    name "check deck"

    css ".low { color: #777777; background: #888888; }"

    slide "good" do
      heading "A good slide </script>"
      text_area(text: "This slide has no problem.")
    end

    slide "long" do
      heading "Long"

      code "js" do
        reveal [1, 2]
        text "const a = 1;\\nconst b = [#{Enum.join(1..120, ", ")}];\\n"
      end
    end

    slide "low" do
      heading "Low"
      text_area(text: "Grey on grey", class: "low")
    end
  end
  """

  # A deck with no problem.
  @good """
  defmodule GoodCheckDeck do
    use Expresso

    name "good check deck"
    dim_contrast 4.5

    slide "start" do
      heading "The start"

      list do
        reveal true
        item "One"
        item "Two"
      end
    end
  end
  """

  defp check(dir, source, level, sizes \\ []) do
    input = Path.join(dir, "deck.exs")
    # Each run defines its module with a new name, so the compiler gives no
    # warning for a module that it defines again.
    name = "Deck#{System.unique_integer([:positive])}"
    File.write!(input, String.replace(source, ~r/defmodule \w+/, "defmodule #{name}"))

    {output, stderr} =
      with_io(:stderr, fn ->
        capture_io(fn ->
          send(self(), {:status, Expresso.Check.run(input, nil, level, sizes)})
        end)
      end)

    assert_dim_warning(source, stderr)
    assert_received {:status, status}
    {status, output}
  end

  # At a dim contrast of 4.5, a light theme does not dim each role, and
  # `Expresso.ThemeVerifier` gives a warning when the check compiles the deck.
  # A deck without the option gets no warning. The function writes the rest of
  # the standard error again, such as an error of the check.
  defp assert_dim_warning(source, stderr) do
    {warnings, rest} =
      stderr
      |> without_ansi()
      |> String.split("\n\n", trim: true)
      |> Enum.split_with(&String.starts_with?(&1, "warning: "))

    if source =~ "dim_contrast 4.5",
      do: assert(["warning: at a dim contrast of 4.5:1" <> _] = warnings),
      else: assert(warnings == [])

    IO.write(:stderr, Enum.map(rest, &[&1, "\n\n"]))
  end

  # The text without the ANSI escape codes. With ANSI on, as in `mix check`, the
  # compiler writes `warning:` in color, and the text then does not start with
  # `warning: `.
  defp without_ansi(text), do: String.replace(text, ~r/\e\[[0-9;]*m/, "")

  test "--check=layout finds a long line of code at its step", %{tmp_dir: dir} do
    {status, output} = check(dir, @deck, :layout)

    assert status == 1

    assert output =~
             "the layout at 1920 × 1080\nBrowser: #{System.get_env("EXPRESSO_CHROMIUM")}\n"

    assert output =~ "  - Slide 2 “long”, step 2: 1 line breaks in the code “const a = 1;"
    refute output =~ "color-contrast"
  end

  test "--check=a11y names the text with a low contrast one time, and each problem of the layout",
       %{
         tmp_dir: dir
       } do
    {status, output} = check(dir, @deck, :a11y)

    assert status == 1
    assert output =~ "and axe-core at each step and in each view\n"
    assert output =~ "  - Slide 2 “long”, step 2: 1 line breaks in the code “const a = 1;"

    assert output =~
             ~r/  - Slide 3 “low”, step 1: color-contrast, Elements must meet minimum color contrast .*: the text area “Grey on grey”\n/

    # The overview and the handout view hold a copy of the text, and a step
    # already gives it.
    refute output =~ "The overview: color-contrast"
    refute output =~ "The handout view: color-contrast"
    refute output =~ ".low"
  end

  # The same text on two slides, with a low contrast and with an `area` that has
  # no alternative text. Slide 1 shows it at two steps. The overview, the
  # handout view and the menu hold a copy of each slide. axe-core reads the
  # contrast in the first two only, and it reads the `area` in each copy.
  @same """
  defmodule SameCheckDeck do
    use Expresso

    name "same check deck"
    css ".low { color: #dddddd; background: #ffffff; }"

    text = ~S(A pale text <map name="m"><area href="https://example.com"></map>)

    slide "one" do
      heading "One"
      steps 2
      text_area(text: text, class: "low")
    end

    slide "two" do
      heading "Two"
      text_area(text: text, class: "low")
    end
  end
  """

  test "--check=a11y names the same text on two slides one time for each slide", %{tmp_dir: dir} do
    {status, output} = check(dir, @same, :a11y)

    assert status == 1

    problems =
      for "  - " <> line <- String.split(output, "\n"), line =~ "the text area" do
        [where, rule, _help, element] = String.split(line, ~r/: |, (?=Elem|Active)/)
        {where, rule, element}
      end

    assert Enum.sort(problems) == [
             {"Slide 1 “one”, step 1", "area-alt", "the text area “A pale text”"},
             {"Slide 1 “one”, step 1", "color-contrast", "the text area “A pale text”"},
             {"Slide 2 “two”, step 1", "area-alt", "the text area “A pale text”"},
             {"Slide 2 “two”, step 1", "color-contrast", "the text area “A pale text”"}
           ]

    assert String.ends_with?(output, "\n4 problems.\n")
  end

  test "--check=a11y gives the error that stops the check, and each problem of the layout",
       %{tmp_dir: dir} do
    # An axe-core whose run rejects.
    axe = Path.join(dir, "axe.min.js")
    File.write!(axe, ~s|window.axe = { run: () => Promise.reject(new Error("axe failed")) };|)
    previous = System.get_env("EXPRESSO_AXE")
    System.put_env("EXPRESSO_AXE", axe)

    on_exit(fn ->
      if previous,
        do: System.put_env("EXPRESSO_AXE", previous),
        else: System.delete_env("EXPRESSO_AXE")
    end)

    {status, output} = check(dir, @deck, :a11y)

    assert status == 1
    assert output =~ "  - Slide 2 “long”, step 2: 1 line breaks in the code “const a = 1;"
    assert output =~ "  - The check stopped: Error: axe failed\n"
  end

  test "--check=browser presses each key, and finds no problem in a good deck", %{tmp_dir: dir} do
    {status, output} = check(dir, @good, :browser)

    assert output =~ "and the keys of the presenter in Playwright\nBrowser: "
    assert {status, output} == {0, output}
    assert String.ends_with?(output, "\nNo problems.\n")
  end

  test "--check=a11y finds no problem in a good deck with a slide that has a step 0", %{
    tmp_dir: dir
  } do
    {status, output} = check(dir, @good, :a11y)

    assert {status, output} == {0, output}
    assert String.ends_with?(output, "\nNo problems.\n")
  end

  # A deck with a decorative diagram. The diagram is wide, so its text is not
  # too small for the layout check.
  @decorative """
  defmodule DecorativeCheckDeck do
    use Expresso

    name "decorative check deck"

    slide "one" do
      heading "One"

      diagram "#{Path.expand("test/fixtures/flow.svg")}" do
        alt ""
        width "90%"
      end
    end
  end
  """

  test "--check=a11y finds no problem in a diagram with an empty alt text", %{tmp_dir: dir} do
    {status, output} = check(dir, @decorative, :a11y)

    assert {status, output} == {0, output}

    assert output =~
             "  - Slide 1 “one”: 1 × a diagram with an empty alt text, so a screen reader skips it.\n"

    assert String.ends_with?(output, "\nNo problems.\n")
  end

  test "a failed launch of the browser stops Playwright, so the next run starts", %{
    tmp_dir: dir
  } do
    {:ok, deck} =
      Expresso.to_deck(
        Expresso.Builder.deck(
          [Expresso.Builder.slide("one", heading: "One", elements: [])],
          name: "launch"
        )
      )

    html = Expresso.Deck.render(deck)
    {:ok, tools} = Expresso.Check.Session.find([File.cwd!()])
    env = Map.put(System.get_env(), "EXPRESSO_CHROMIUM", Path.join(dir, "none"))

    assert {:error, "Playwright did not start Chromium: " <> _} =
             Expresso.Check.Session.run(html, deck, tools, env: env)

    assert {:ok, [{{{1920, 1080}, nil}, result}]} =
             Expresso.Check.Session.run(html, deck, tools)

    assert result.layout == []
  end

  # Playwright logs two debug messages for each call. The log of a project goes
  # to the standard output, as the report does.
  test "--check=browser logs no debug message of Playwright" do
    # `test_helper.exs` stops these messages for the other tests.
    Logger.delete_application_level(:playwright)
    on_exit(fn -> Logger.put_application_level(:playwright, :info) end)

    deck = Expresso.Builder.deck([Expresso.Builder.slide("one", heading: "One")], name: "log")
    {:ok, tools} = Expresso.Check.Session.find([File.cwd!()])

    log =
      capture_log(fn ->
        assert {:ok, [_run]} =
                 Expresso.Check.Session.run(Expresso.Deck.render(deck), deck, tools)
      end)

    assert log == ""
    assert Logger.get_process_level(self()) == nil
  end

  # A script with a loop that does not end. The session reads the errors of the
  # script after the last key, and the page then gives no answer.
  @loop """
  <script>
  Object.defineProperty(window, "__expressoErrors", { get() { while (true) {} } });
  </script>
  """

  test "--check=browser stops when a script of the page does not end", %{tmp_dir: dir} do
    deck = Expresso.Builder.deck([Expresso.Builder.slide("one", heading: "One")], name: "loop")
    html = String.replace(Expresso.Deck.render(deck), "</body>", @loop <> "</body>")
    {:ok, tools} = Expresso.Check.Session.find([File.cwd!()])
    driver = recorded(dir, "driver", tools.cli)
    chromium = recorded(dir, "chromium", System.fetch_env!("EXPRESSO_CHROMIUM"))
    env = Map.put(System.get_env(), "EXPRESSO_CHROMIUM", chromium)

    run =
      Task.async(fn ->
        Expresso.Check.Session.run(html, deck, %{tools | cli: driver}, env: env, timeout: 3_000)
      end)

    assert {:ok, {:error, message}} = Task.yield(run, 60_000) || Task.shutdown(run)
    assert message =~ ~r/^The page did not answer in 3 s when the check read the errors/

    # No process of the driver and of the browser stays.
    for name <- ["driver", "chromium"] do
      assert [group] = dir |> Path.join(name <> ".pid") |> File.read!() |> String.split()
      assert ended?(group), "a process of #{name} still runs"
    end
  end

  # A script that writes its process id to a file, and then runs a program with
  # the same process id. The path of the script takes the place of the program.
  defp recorded(dir, name, program) do
    path = Path.join(dir, name)

    File.write!(path, """
    #!/bin/sh
    echo $$ >> "#{path}.pid"
    exec "#{program}" "$@"
    """)

    File.chmod!(path, 0o755)
    path
  end

  # Whether the process and each process of its group ended, after 5 seconds at
  # most. Playwright starts the browser in a group of its own, and the group holds
  # the process of the page.
  defp ended?(group, tries \\ 50) do
    {processes, 0} = System.cmd("ps", ["-A", "-o", "pid=,pgid="])

    cond do
      group not in String.split(processes) ->
        true

      tries == 0 ->
        false

      true ->
        Process.sleep(100)
        ended?(group, tries - 1)
    end
  end

  test "--check=browser finds a key that does not move, and an error of the script" do
    {deck, warning} =
      with_io(:stderr, fn ->
        Expresso.Builder.deck(
          [
            Expresso.Builder.slide("one",
              heading: "One",
              elements: [
                Expresso.Builder.text_area(text: "a"),
                Expresso.Builder.text_area(text: "b", at: 2)
              ]
            )
          ],
          name: "broken keys",
          dim_contrast: 4.5
        )
      end)

    assert without_ansi(warning) =~ "warning: at a dim contrast of 4.5:1"

    # A script that takes the key `j` before the presenter, and an error.
    script = """
    <script>
    addEventListener("keydown", (event) => {
      if (event.key === "j") event.stopImmediatePropagation();
    }, true);
    setTimeout(() => { throw new Error("boom"); }, 0);
    </script>
    """

    html = String.replace(Expresso.Deck.render(deck), "</head>", script <> "</head>")
    {:ok, tools} = Expresso.Check.Session.find([File.cwd!()])
    {:ok, [{{{1920, 1080}, nil}, result}]} = Expresso.Check.Session.run(html, deck, tools)

    assert result.layout == []
    assert result.accessibility == []

    assert "The keys: j at 1.1 shows 1.1, and not the next step 1.2" in result.session
    assert Enum.any?(result.session, &(&1 =~ ~r/^The script: .*boom/))
  end

  # A deck with two variants. The text has a low contrast in the dark variant
  # only.
  @variants """
  defmodule VariantsCheckDeck do
    use Expresso

    name "variants check deck"
    theme light: :default, dark: :dracula
    dim_contrast 4.5
    css ":root[data-scheme=dark] .quiet { color: #777777; background: #888888; }"

    slide "start" do
      heading "Two variants"
      text_area(text: "Grey on grey in the dark", class: "quiet")
    end
  end
  """

  test "--check=a11y checks each variant, and names the variant of a problem", %{tmp_dir: dir} do
    {status, output} = check(dir, @variants, :a11y)

    assert status == 1
    assert output =~ "in the light and the dark variants\n"

    assert output =~
             "  - Slide 1 “start”, step 1 (dark): color-contrast, Elements must meet minimum color contrast"

    refute output =~ "(light)"
  end

  test "--check=browser checks each variant, and presses the keys one time", %{tmp_dir: dir} do
    {status, output} = check(dir, @variants, :browser)

    assert status == 1
    assert output =~ "in the light and the dark variants\n"
    assert output =~ "  - Slide 1 “start”, step 1 (dark): color-contrast"
    refute output =~ "The keys"
    refute output =~ "(light)"
  end

  # A hidden slide with small and muted text: a comment in code, a table with a
  # caption and a footnote (issue #783). The deck has a light and a dark theme.
  @hidden """
  defmodule HiddenCheckDeck do
    use Expresso

    name "hidden check deck"
    theme light: :default, dark: :dracula

    slide "one" do
      heading "One"
    end

    slide "backup" do
      hidden true
      heading "Backup"

      code "elixir" do
        text "# A comment\nrun()"
      end

      table do
        caption "The numbers"
        header true
        row ["Name", "Value"]
        row ["alpha", "1"]
      end

      footnote "The reviews of a conference."
    end
  end
  """

  test "--check=a11y finds no problem in a hidden slide with small text", %{tmp_dir: dir} do
    {status, output} = check(dir, @hidden, :a11y)

    assert {status, output} == {0, output}
    assert String.ends_with?(output, "\nNo problems.\n")
  end

  # axe-core gives no contrast for a small text in an element that has a
  # pseudo-element with an absolute position and a background color. The label
  # of a hidden slide has no such position, so the check still measures each
  # text of the page.
  test "--check=a11y finds the low contrast of a hidden slide in the overview", %{tmp_dir: dir} do
    css = ~s|css ":root { --hidden-slide-opacity: 0.45; }"|
    source = String.replace(@hidden, "  slide \"one\"", "  #{css}\n\n  slide \"one\"")
    {status, output} = check(dir, source, :a11y)

    assert status == 1

    # A problem of the two variants has no name of a variant.
    assert output =~ ~r/  - The overview: color-contrast, .*the code “# A comment run\(\)”/
  end

  # A box of 1500 px fits the slide of a page of 16:9, and it goes past an edge
  # of the slide of a page of 4:3. The width is in pixels, so the fonts of the
  # browser do not change the result.
  @wide """
  defmodule WideCheckDeck do
    use Expresso

    name "wide check deck"
    css ".wide { width: 1500px; max-width: none; flex: none; } .wide img { width: 100%; height: 100px; }"

    slide "wide" do
      heading "Wide"

      image "#{Path.expand("test/fixtures/dot.png")}" do
        alt "A wide image"
        class "wide"
      end
    end
  end
  """

  test "--check=layout checks each size of --size, and names the size of a problem", %{
    tmp_dir: dir
  } do
    {status, output} = check(dir, @wide, :layout, [{1920, 1080}, {1024, 768}])

    assert status == 1
    assert output =~ "the layout at 1920 × 1080 and 1024 × 768\n"

    assert output =~
             ~r/  - Slide 1 “wide”, step 1 \(1024 × 768\): the image .* past the (left|right) edge/

    refute output =~ "(1920 × 1080)"

    assert {0, small} = check(dir, @wide, :layout, [{1920, 1080}])
    assert small =~ "the layout at 1920 × 1080\n"
  end

  # The name of the deck takes a line above the heading. The chart takes the
  # height that is left, so it fits in a small window (issue #238).
  @named_chart """
  defmodule NamedChartDeck do
    use Expresso

    name "named chart deck"

    slide "energy" do
      heading "Energy in a year"

      chart :bar do
        title "Energy"
        categories ["a", "b"]
        series "x", [1, 2]
      end
    end
  end
  """

  test "--check=layout finds no problem for a chart in a deck with a name in a small window",
       %{tmp_dir: dir} do
    assert {0, output} = check(dir, @named_chart, :layout, [{1280, 720}, {1920, 1080}])
    assert output =~ "the layout at 1280 × 720 and 1920 × 1080\n"
  end

  # A heading of four lines at 1280 × 720 leaves a small height, so the
  # chart and its text become small. At 1.5rem, a line of the heading holds
  # approximately 33 characters. The chart stays in the window (issue
  # #248).
  @small_chart String.replace(
                 @named_chart,
                 ~s(heading "Energy in a year"),
                 ~s(heading "Energy in a year, by the source of the energy, by the region of the country, by the hour of the day and by the kind of user")
               )

  test "--check=layout finds a chart with text that is too small to read", %{tmp_dir: dir} do
    {status, output} = check(dir, @small_chart, :layout, [{1280, 720}, {1920, 1080}])

    assert status == 1

    assert output =~
             ~r/  - Slide 1 “energy”, step 1 \(1280 × 720\): the text in the chart “Energy” is \d+(\.\d)? px, less than 1\/60 of the window height \(12 px\)\n/

    refute output =~ "(1920 × 1080)"
    refute output =~ "past the"
  end

  test "--check=browser checks each size in Playwright", %{tmp_dir: dir} do
    {status, output} = check(dir, @wide, :browser, [{1920, 1080}, {1024, 768}])

    assert status == 1
    assert output =~ "the layout at 1920 × 1080 and 1024 × 768, axe-core"
    assert output =~ ~r/  - Slide 1 “wide”, step 1 \(1024 × 768\): the image/
    refute output =~ "The keys"
  end

  @math """
  defmodule MathCheckDeck do
    use Expresso

    name "math check deck"

    slide "the proof" do
      heading "The proof"

      math do
        reveal true
        line tex: ~S"(a + b)^2"
        line "=", tex: ~S"\\part{sum}{a^2 + 2ab + b^2}", why: "multiply out"

        part "line1" do
          on 3, state: :alert
        end
      end
    end
  end
  """

  test "--check=a11y finds no problem in a derivation with parts at each step", %{tmp_dir: dir} do
    {status, output} = check(dir, @math, :a11y)

    assert {status, output} == {0, output}
    assert String.ends_with?(output, "\nNo problems.\n")
  end

  # The overview shows two slides with a toc, and the handout view shows two
  # pages of slide 1.
  @toc """
  defmodule TocCheckDeck do
    use Expresso

    name "toc check deck"
    handout :all

    slide "one" do
      heading "One"
      section "First"
      steps 2
      toc()
    end

    slide "two" do
      heading "Two"
      section "Second"
      toc()
    end
  end
  """

  test "--check=a11y finds no problem in a deck with a toc on two slides", %{tmp_dir: dir} do
    {status, output} = check(dir, @toc, :a11y)

    assert {status, output} == {0, output}
    assert String.ends_with?(output, "\nNo problems.\n")
  end

  test "--check=a11y finds no problem in a good deck", %{tmp_dir: dir} do
    {status, output} = check(dir, @good, :a11y)

    assert {status, output} == {0, output}
    assert String.ends_with?(output, "\nNo problems.\n")
  end

  # A deck of one slide with two steps. The text keeps its full color at step
  # 1, and it dims below the contrast limit at step 2. The check ends at the
  # last step, so the current step is the slide of the last step.
  @dimmed """
  defmodule DimmedCheckDeck do
    use Expresso

    name "dimmed check deck"

    slide "only" do
      steps 2

      callout :tip do
        speed 5000
        on 2, state: :dim
        text_area(text: "Dim at step 2")
      end
    end
  end
  """

  # Issue #659: the check restores the current step between the layout check
  # and axe-core. With the animations on, that change started transitions, and
  # axe-core read the colors in the middle of one. The report then named
  # step 1 for a text that fails at step 2 only.
  test "--check=a11y names the step where the text fails, and not an earlier step", %{
    tmp_dir: dir
  } do
    {_status, output} = check(dir, @dimmed, :a11y)

    refute output =~ "Slide 1 “only”, step 1: color-contrast"
    assert output =~ "Slide 1 “only”, step 2: color-contrast"
  end
end
