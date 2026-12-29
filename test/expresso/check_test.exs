defmodule Expresso.CheckTest do
  # The tests write the warnings of a theme to the standard error, so they do
  # not run with a test that captures it.
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Expresso.Builder
  alias Expresso.Check
  alias Expresso.Check.{Browser, Document}
  alias Expresso.Element.Diagram.{D2, Graphviz, Pele}

  doctest Expresso.Check, only: [named: 2, variants: 1]
  doctest Expresso.Check.Document
  doctest Expresso.Check.Browser
  doctest Expresso.Check.Session

  @moduletag :tmp_dir

  # Write a deck script that makes its deck with `Expresso.Builder`.
  defp deck_file(dir, name, source) do
    path = Path.join(dir, name)
    File.write!(path, "alias Expresso.Builder, as: B\n" <> source)
    path
  end

  # Run the check, and return the exit status, the standard output and the
  # standard error.
  defp run(args) do
    error =
      capture_io(:stderr, fn ->
        output =
          capture_io(fn ->
            send(self(), {:status, Check.run(args.input, args[:output], args.level)})
          end)

        send(self(), {:output, output})
      end)

    assert_received {:status, status}
    assert_received {:output, output}
    {status, output, error}
  end

  describe "--check with no tool" do
    test "a good deck gives no problem and the exit status 0", %{tmp_dir: dir} do
      input =
        deck_file(dir, "good.exs", """
        B.deck([B.slide("one", heading: "Hello", elements: [])], name: "Good")
        """)

      {status, output, _error} = run(%{input: input, level: :basic})

      assert status == 0
      assert output =~ "Check of #{input}: 1 slide\n"
      assert output =~ "Checks: the render, the theme and the text for a screen reader"
      assert output =~ ~r/Notes:\n  - The document is \d+ KB\. The largest files: font\/woff2 /
      refute output =~ "Slide 1"
      assert String.ends_with?(output, "\nNo problems.\n")
    end

    test "writes the HTML to the output file", %{tmp_dir: dir} do
      input =
        deck_file(dir, "out.exs", """
        B.deck([B.slide("one", heading: "Hello", elements: [])], name: "Out")
        """)

      output = Path.join(dir, "out.html")
      {0, _report, _error} = run(%{input: input, output: output, level: :basic})

      assert "<!DOCTYPE html>" <> _ = File.read!(output)
    end

    test "a theme under a minimum of contrast is a problem, with the exit status 1", %{
      tmp_dir: dir
    } do
      input =
        deck_file(dir, "pale.exs", """
        colors = Map.merge(Expresso.Palette.Builtin.fetch!(:default).colors, %{base03: "#dddddd"})
        B.deck([B.slide("one", heading: "Pale", elements: [])], name: "Pale", theme: [colors: colors])
        """)

      {status, output, _error} = run(%{input: input, level: :basic})

      assert status == 1
      assert output =~ "\nProblems:\n  - Theme: the theme gives "
      assert output =~ "\n  - Theme: the theme gives code_comment a contrast of 1.28:1"
      assert output =~ ~r/\n\d+ problems\.\n\z/
    end

    test "a theme that does not dim at the dim_contrast is a note, with the exit status 0", %{
      tmp_dir: dir
    } do
      input =
        deck_file(dir, "strict.exs", """
        B.deck([B.slide("one", heading: "Strict", elements: [])],
          name: "Strict",
          theme: :solarized_light,
          dim_contrast: 4.5
        )
        """)

      {status, output, _error} = run(%{input: input, level: :basic})

      assert status == 0

      assert output =~
               "\n  - Theme: at a dim contrast of 4.5:1, the theme gives --dim-opacity 1.0"

      assert String.ends_with?(output, "\nNo problems.\n")
    end

    test "notes an image and a diagram with no alt text, and a slide with no visible heading", %{
      tmp_dir: dir
    } do
      input =
        deck_file(dir, "notes.exs", """
        B.deck(
          [
            B.slide("one", heading: "Pictures", elements: [B.image("#{Path.expand("test/fixtures/dot.png")}")]),
            B.slide(elements: [B.diagram("#{Path.expand("test/fixtures/flow.svg")}")]),
            B.slide(sr_heading: false, elements: [B.text_area(text: "Quiet")])
          ],
          name: "Notes"
        )
        """)

      {status, output, _error} = run(%{input: input, level: :basic})

      assert status == 0

      assert output =~
               "  - Slide 1 “one”: 1 × an image with no alt text, so a screen reader skips it.\n"

      assert output =~
               "  - Slide 2: 1 × a diagram with no alt text, so a screen reader reads the text of its SVG.\n"

      assert output =~ "  - Slide 2: only a hidden heading, so the slide shows no title.\n"
      assert output =~ "  - Slide 3: no h1, so a screen reader finds no name for the slide.\n"
    end

    test "an input that does not render is an error, with the exit status 1", %{tmp_dir: dir} do
      input = deck_file(dir, "bad.exs", ":not_a_deck\n")
      {status, output, error} = run(%{input: input, level: :basic})

      assert status == 1
      assert output == ""
      assert error =~ "must return an Expresso.Deck struct"

      {1, "", missing} = run(%{input: Path.join(dir, "missing.exs"), level: :basic})
      assert missing =~ "Couldn't find input file"
    end
  end

  # The notes of one slide with a visible heading and these elements.
  defp slide_notes(elements) do
    [Builder.slide("one", heading: "One", elements: elements)]
    |> Builder.deck(name: "Notes")
    |> Expresso.Deck.render()
    |> Document.slides()
    |> Map.fetch!(:notes)
  end

  describe "Document.slides/1 and a diagram" do
    # A graph with its SVG, as `Diagram.draw/1` returns it, so these tests run
    # without the tools.
    defp drawn(src, svg, opts \\ []),
      do: struct!(Builder.diagram(src, opts), svg: svg, names: [])

    defp graphviz,
      do: "test/fixtures/graphviz/flow.svg" |> File.read!() |> Graphviz.name() |> elem(0)

    test "a graph with a list for a screen reader gives no note" do
      {d2, _names} = D2.name(File.read!("test/fixtures/d2/flow.svg"))

      {mermaid, _names} =
        "test/fixtures/mermaid/flowchart.json" |> File.read!() |> JSON.decode!() |> Pele.name()

      assert slide_notes([drawn("flow.dot", graphviz())]) == []
      assert slide_notes([drawn("flow.d2", d2)]) == []
      assert slide_notes([drawn("flowchart.mmd", mermaid)]) == []
    end

    test "a diagram with no list and no alt text gives a note" do
      note =
        "Slide 1: 1 × a diagram with no alt text, so a screen reader reads the text of its SVG."

      # A graph with no node, such as an `info` diagram of Mermaid.
      bare = "<svg><text>Only a title</text></svg>"
      file = "test/fixtures/flow.svg"

      assert slide_notes([Builder.diagram(file)]) == [note]
      assert slide_notes([drawn("bare.mmd", bare)]) == [note]
      assert slide_notes([drawn("flow.dot", graphviz()), Builder.diagram(file)]) == [note]
      assert [two] = slide_notes([Builder.diagram(file), drawn("bare.mmd", bare)])
      assert two =~ "2 × a diagram with no alt text"
    end

    test "a diagram with an empty alt text gives the note that a screen reader skips it" do
      note = "Slide 1: 1 × a diagram with an empty alt text, so a screen reader skips it."
      file = "test/fixtures/flow.svg"

      assert slide_notes([Builder.diagram(file, alt: "")]) == [note]
      assert slide_notes([Builder.diagram(file, alt: "  ")]) == [note]
      assert slide_notes([drawn("flow.dot", graphviz(), alt: "")]) == [note]

      assert slide_notes([Builder.diagram(file), Builder.diagram(file, alt: "")]) == [
               "Slide 1: 1 × a diagram with no alt text, so a screen reader reads the text of its SVG.",
               note
             ]
    end

    test "a diagram with alt text gives no note" do
      assert slide_notes([Builder.diagram("test/fixtures/flow.svg", alt: "The flow")]) == []
      assert slide_notes([drawn("flow.dot", graphviz(), alt: "The flow")]) == []
    end
  end

  describe "Document.slides/1 and the title of a video, a sound or an embed" do
    defp media(title) do
      [
        Builder.video("test/fixtures/clip.webm", title: title, poster: "test/fixtures/dot.png"),
        Builder.audio("test/fixtures/chime.wav", title: title),
        Builder.embed("test/fixtures/page.html", title: title, fallback: "test/fixtures/dot.png")
      ]
    end

    test "an empty title gives a note that names the element, and not an image" do
      notes =
        for name <- ["a video", "a sound", "an embed"] do
          "Slide 1: 1 × #{name} with an empty title option, so a screen reader finds no name for it."
        end

      assert "" |> media() |> slide_notes() == notes
      assert "" |> media() |> Enum.map(&slide_notes([&1])) == Enum.map(notes, &[&1])
    end

    test "a title gives no note" do
      assert "The demo" |> media() |> slide_notes() == []
    end

    test "an image with no alt text beside a video keeps its note" do
      [video | _rest] = media("")
      image = Builder.image("test/fixtures/dot.png")

      assert [
               "Slide 1: 1 × an image with no alt text, so a screen reader skips it.",
               "Slide 1: 1 × a video with an empty title option" <> _rest
             ] = slide_notes([video, image])
    end
  end

  describe "check_deck/4" do
    test "checks a deck struct, names the output file in the report, and writes the HTML", %{
      tmp_dir: dir
    } do
      deck =
        Expresso.Builder.deck(
          [Expresso.Builder.slide("one", heading: "Hello", elements: [])],
          name: "Good"
        )

      output = Path.join(dir, "good.html")

      assert {:ok, report} = Check.check_deck(deck, output, :basic)
      assert report.problems == 0
      assert report.text =~ "Check of #{output}: 1 slide\n"
      assert String.ends_with?(report.text, "\nNo problems.\n")
      assert "<!DOCTYPE html>" <> _html = File.read!(output)
    end

    test "returns the error of a missing tool before it writes the HTML", %{tmp_dir: dir} do
      deck =
        Expresso.Builder.deck([Expresso.Builder.slide("one", heading: "Hello", elements: [])])

      output = Path.join(dir, "never.html")
      previous = System.get_env("EXPRESSO_AXE")
      System.put_env("EXPRESSO_AXE", "/none/axe.js")

      try do
        assert {:error, _message} = Check.check_deck(deck, output, :a11y)
        refute File.exists?(output)
      after
        if previous,
          do: System.put_env("EXPRESSO_AXE", previous),
          else: System.delete_env("EXPRESSO_AXE")
      end
    end
  end

  describe "the sandbox of the browser" do
    # A browser that prints its arguments.
    defp echo_browser(dir) do
      path = Path.join(dir, "echo-browser")
      File.write!(path, "#!/bin/sh\necho \"$@\"\n")
      File.chmod!(path, 0o755)
      path
    end

    test "starts with the sandbox when the variable is not set", %{tmp_dir: dir} do
      assert {:ok, output} = Browser.command(echo_browser(dir), [], dir, env: %{})
      assert output =~ "--headless"
      refute output =~ "--no-sandbox"
    end

    test "starts with the sandbox when the variable has another value", %{tmp_dir: dir} do
      env = %{"EXPRESSO_NO_SANDBOX" => "0"}
      assert {:ok, output} = Browser.command(echo_browser(dir), [], dir, env: env)
      refute output =~ "--no-sandbox"
    end

    test "starts with --no-sandbox when the variable is 1 or true", %{tmp_dir: dir} do
      for value <- ["1", "true"] do
        env = %{"EXPRESSO_NO_SANDBOX" => value}
        assert {:ok, output} = Browser.command(echo_browser(dir), [], dir, env: env)
        assert output =~ "--no-sandbox"
      end
    end
  end

  describe "the tools of the levels" do
    test "a missing browser gives an error that tells how to install one", %{tmp_dir: dir} do
      assert {:error, message} = Browser.find(%{"EXPRESSO_CHROMIUM" => Path.join(dir, "none")})
      assert message =~ "EXPRESSO_CHROMIUM gives"

      assert {:ok, path} = Browser.find(%{"EXPRESSO_CHROMIUM" => deck_file(dir, "chrome", "")})
      assert path == Path.join(dir, "chrome")
    end

    test "finds the headless shell of Playwright before its Chromium", %{tmp_dir: dir} do
      shell = Path.join(dir, "chromium_headless_shell-1194/chrome-linux/headless_shell")
      chromium = Path.join(dir, "chromium-1194/chrome-linux/chrome")

      for path <- [shell, chromium] do
        File.mkdir_p!(Path.dirname(path))
        File.write!(path, "")
      end

      env = %{"PLAYWRIGHT_BROWSERS_PATH" => dir}
      assert Browser.playwright(env) == shell
      assert Browser.find(env) == {:ok, shell}

      File.rm!(shell)
      assert Browser.playwright(env) == chromium
    end

    test "finds the Playwright browser with the largest revision as an integer",
         %{tmp_dir: dir} do
      paths =
        for revision <- [999, 1194, 1200] do
          path = Path.join(dir, "chromium_headless_shell-#{revision}/chrome-linux/headless_shell")
          File.mkdir_p!(Path.dirname(path))
          File.write!(path, "")
          path
        end

      # As text, "999" comes after "1200", so a sort as text finds the revision 999.
      assert Browser.playwright(%{"PLAYWRIGHT_BROWSERS_PATH" => dir}) == Enum.at(paths, 2)
    end

    test "looks for node_modules in each given directory before a parent", %{tmp_dir: dir} do
      deck_dir = Path.join(dir, "project/talk")
      old_axe = Path.join(dir, "node_modules/axe-core/axe.min.js")
      new_axe = Path.join(deck_dir, "node_modules/axe-core/axe.min.js")

      for path <- [old_axe, new_axe] do
        File.mkdir_p!(Path.dirname(path))
        File.write!(path, "")
      end

      env = %{"EXPRESSO_TOOLS" => Path.join(dir, "tools")}
      directories = [Path.join(dir, "project"), deck_dir]

      assert Browser.find_axe(directories, env) == {:ok, new_axe}

      assert Enum.take(Browser.places(directories, env), 3) ==
               [Path.join(dir, "project"), deck_dir, dir]
    end

    test "a page narrower than the browser can make is an error", %{tmp_dir: dir} do
      # A fake Chrome with a minimum width of 500 px. The probe page writes the
      # width 500 for each window narrower than 500 px, and the check page too.
      browser = Path.join(dir, "chrome")

      File.write!(browser, ~S"""
      #!/bin/sh
      for arg; do
        case "$arg" in
          --window-size=*) size=${arg#--window-size=}; width=${size%,*}; height=${size#*,} ;;
        esac
      done
      [ "$width" -lt 500 ] && width=500
      case "$arg" in
        *size.html) echo "<body data-size=\"$width $height\"></body>" ;;
        *) echo "<script type=\"application/json\" id=\"check-result\">{\"width\":$width,\"height\":$height,\"layout\":[]}</script>" ;;
      esac
      """)

      File.chmod!(browser, 0o755)

      assert {:error, message} = Browser.run("<body></body>", browser, nil, size: {375, 667})
      assert message =~ "made a page of 500 × 667, and not of 375 × 667"
      assert message =~ "narrower than 500 px"

      assert {:ok, %{width: 640, height: 480}} =
               Browser.run("<body></body>", browser, nil, size: {640, 480})
    end

    test "knows a command that installs a snap", %{tmp_dir: dir} do
      snap = deck_file(dir, "snap", "")
      link = Path.join(dir, "chromium")
      File.ln_s!(snap, link)

      script = Path.join(dir, "chromium-browser")
      File.write!(script, "#!/bin/sh\necho 'install the snap'\nexec snap install chromium\n")
      chrome = Path.join(dir, "chrome")
      File.write!(chrome, "#!/bin/sh\nexec /opt/chrome/chrome \"$@\"\n")

      assert Browser.snap?(link)
      assert Browser.snap?(script)
      refute Browser.snap?(chrome)
      refute Browser.snap?(Path.join(dir, "none"))
    end

    test "finds axe-core in node_modules of a directory or a parent", %{tmp_dir: dir} do
      axe = Path.join(dir, "node_modules/axe-core/axe.min.js")
      File.mkdir_p!(Path.dirname(axe))
      File.write!(axe, "")
      deck = Path.join(dir, "talks/one")
      File.mkdir_p!(deck)

      assert Browser.find_axe([deck], %{}) == {:ok, axe}
      assert Browser.find_axe([deck], %{"EXPRESSO_AXE" => axe}) == {:ok, axe}
    end

    test "finds axe-core in the directory of the tools", %{tmp_dir: dir} do
      axe = Path.join(dir, "tools/node_modules/axe-core/axe.min.js")
      File.mkdir_p!(Path.dirname(axe))
      File.write!(axe, "")

      assert Browser.find_axe(["/"], %{"EXPRESSO_TOOLS" => Path.join(dir, "tools")}) == {:ok, axe}
    end

    test "a missing axe-core gives an error that tells how to install it", %{tmp_dir: dir} do
      assert {:error, message} = Browser.find_axe(["/"], %{"EXPRESSO_TOOLS" => dir})
      assert message =~ "mix expresso --install-check-tools"
      assert message =~ "npm install --save-dev axe-core"

      assert {:error, message} = Browser.find_axe([dir], %{"EXPRESSO_AXE" => "/none/axe.js"})
      assert message =~ "EXPRESSO_AXE gives /none/axe.js"
    end

    test "a missing tool stops the check before the render", %{tmp_dir: dir} do
      input = deck_file(dir, "never.exs", "raise \"rendered\"\n")
      previous = System.get_env("EXPRESSO_AXE")
      System.put_env("EXPRESSO_AXE", "/none/axe.js")

      try do
        {status, "", error} = run(%{input: input, level: :a11y})
        assert status == 1
        refute error =~ "rendered"
      after
        if previous,
          do: System.put_env("EXPRESSO_AXE", previous),
          else: System.delete_env("EXPRESSO_AXE")
      end
    end

    test "a browser that does not end in its time is stopped, with an error", %{tmp_dir: dir} do
      browser = Path.join(dir, "slow")
      File.write!(browser, "#!/bin/sh\nsleep 30\n")
      File.chmod!(browser, 0o755)

      {time, result} =
        :timer.tc(fn -> Browser.run("<body></body>", browser, nil, probe_timeout: 300) end)

      assert {:error, message} = result
      assert message =~ "did not end in 0 s"
      assert time < 10_000_000
    end

    test "a browser that fails gives its exit status", %{tmp_dir: dir} do
      browser = Path.join(dir, "failing")
      File.write!(browser, "#!/bin/sh\nexit 3\n")
      File.chmod!(browser, 0o755)

      assert Browser.run("<body></body>", browser) ==
               {:error, "The browser #{browser} stopped with the exit status 3."}
    end

    test "the browser level tells how to install the npm package playwright", %{tmp_dir: dir} do
      assert {:error, message} = Expresso.Check.Session.find(["/"], %{"EXPRESSO_TOOLS" => dir})
      assert message =~ "mix expresso --install-check-tools"
      assert message =~ "npm install --save-dev playwright axe-core"

      assert {:error, message} =
               Expresso.Check.Session.find([dir], %{"EXPRESSO_PLAYWRIGHT" => "/none/cli.js"})

      assert message =~ "EXPRESSO_PLAYWRIGHT gives /none/cli.js"
    end

    test "a page with no result is an error" do
      assert {:error, "The page wrote no result." <> _} = Browser.result("<body></body>")
    end

    test "the size note names the largest files" do
      uri = fn type, bytes -> ~s( src="data:#{type};base64,#{String.duplicate("A", bytes)}") end
      html = uri.("image/png", 4096) <> uri.("image/jpeg", 8192) <> uri.("image/gif", 100)

      assert %{notes: [note]} = Document.size(html)
      assert note =~ "The largest files: image/jpeg 6 KB, image/png 3 KB."
    end

    test "the size note names a file in an href or an xlink:href of an SVG" do
      data = String.duplicate("A", 4096)

      html =
        ~s(<image href="data:image/png;base64,#{data}"/>) <>
          ~s(<image xlink:href="data:image/webp;base64,#{data}#{data}"/>)

      assert %{notes: [note]} = Document.size(html)
      assert note =~ "The largest files: image/webp 6 KB, image/png 3 KB."
    end

    test "the size note names a file in a url() of the style sheet" do
      data = String.duplicate("A", 4096)

      html =
        ~s|<style>@font-face { src: url("data:font/woff2;base64,#{data}#{data}"); }| <>
          ~s|a { background: url('data:image/png;base64,#{data}'); }| <>
          ~s|b { background: url(data:image/gif;base64,#{data}#{data}#{data}); }</style>|

      assert %{notes: [note]} = Document.size(html)
      assert note =~ "The largest files: image/gif 9 KB, font/woff2 6 KB, image/png 3 KB."
    end
  end
end
