defmodule Expresso.BrowserProcessTest do
  # The browser of these tests is a script, so they need no Chromium.
  use ExUnit.Case, async: true

  alias Expresso.Builder
  alias Expresso.Check.Browser
  alias Expresso.Export

  @moduletag :tmp_dir

  # The time in milliseconds that a test waits for the start or the end of a
  # process, and the time between two looks. The async tests of the full suite
  # make the start of a process slow.
  @wait 30_000
  @interval 50

  # A test that fails stops its browsers here. Each of them also ends after 60
  # seconds.
  setup %{tmp_dir: dir} do
    pids = Path.join(dir, "pids")
    File.mkdir_p!(pids)

    on_exit(fn ->
      for pid <- File.ls!(pids), running?(pid), do: System.cmd("kill", ["-9", pid])
    end)

    %{pids: pids}
  end

  # A browser that writes the size of the small page, and that hangs for each
  # other page. It starts a child process, as Chrome does. Each of the two
  # processes makes a file with its process id as the name. `first` is a part
  # of the script that runs before the browser hangs.
  defp browser(dir, name \\ "chrome", first \\ "") do
    path = Path.join(dir, name)

    File.write!(path, """
    #!/bin/sh
    pids="#{dir}/pids"
    for arg; do
      case "$arg" in --window-size=*) size=${arg#--window-size=} ;; esac
    done
    case "$arg" in
      *size.html) echo "<body data-size=\\"${size%,*} ${size#*,}\\"></body>"; exit ;;
    esac
    #{first}
    sleep 60 &
    : > "$pids/$!"
    : > "$pids/$$"
    exec sleep 60
    """)

    File.chmod!(path, 0o755)
    path
  end

  # A part of the script for `browser/3`: the browser of the address fails when a
  # different browser runs.
  defp fail_at(address) do
    """
    case "$arg" in
      *"##{address}")
        tries=0
        while [ -z "$(ls "$pids")" ] && [ "$tries" -lt 300 ]; do
          sleep 0.1
          tries=$((tries + 1))
        done
        exit 3 ;;
    esac
    """
  end

  # Slide 1 has two steps, and each other slide has one step.
  defp deck do
    box = Builder.text_box(elements: [Builder.text_area(text: "A box")], at: [from: 2])

    Builder.deck([
      Builder.slide("one", elements: [box]),
      Builder.slide("two", elements: []),
      Builder.slide("three", elements: [])
    ])
  end

  defp export(dir, browser) do
    options = %{Export.defaults() | png: Path.join(dir, "png")}
    env = %{"EXPRESSO_CHROMIUM" => browser}
    Export.export_deck(deck(), Path.join(dir, "deck.html"), options, env)
  end

  # Start a process that runs the function, and return it when a browser runs.
  defp start_owner(pids, function) do
    owner = spawn(function)
    on_exit(fn -> Process.exit(owner, :kill) end)
    wait_until("no browser started", fn -> length(File.ls!(pids)) >= 2 end)
    owner
  end

  defp assert_all_end(pids) do
    wait_until("a process of the browser still runs", fn ->
      not Enum.any?(File.ls!(pids), &running?/1)
    end)
  end

  defp wait_until(message, function, tries \\ div(@wait, @interval)) do
    cond do
      function.() ->
        :ok

      tries == 0 ->
        flunk(message)

      true ->
        Process.sleep(@interval)
        wait_until(message, function, tries - 1)
    end
  end

  # A process with the state `Z` ended, and its parent did not read its status.
  defp running?(pid) do
    {state, _status} = System.cmd("ps", ["-o", "stat=", "-p", pid])
    String.trim(state) != "" and not String.starts_with?(state, "Z")
  end

  describe "command/4 stops the browser and its child processes" do
    test "after the timeout", %{tmp_dir: dir, pids: pids} do
      assert {:error, message} = Browser.command(browser(dir), [], dir, timeout: 1_000)
      assert message =~ "did not end in 1 s."
      assert_all_end(pids)
    end

    test "when the calling process stops", %{tmp_dir: dir, pids: pids} do
      browser = browser(dir)
      owner = start_owner(pids, fn -> Browser.command(browser, [], dir) end)

      Process.exit(owner, :kill)
      assert_all_end(pids)
    end
  end

  describe "an export of PNG files stops each browser" do
    test "after an error, which names the slide and the step", %{tmp_dir: dir, pids: pids} do
      browser = browser(dir, "chrome", fail_at("1.2"))

      assert export(dir, browser) ==
               {:error, "Slide 1, step 2: The browser #{browser} stopped with the exit status 3."}

      assert File.ls!(pids) != []
      assert_all_end(pids)
    end

    # The browser of slide 1 hangs. An export that waits for it returns an error of slide 1.
    test "after an error of a later slide", %{tmp_dir: dir, pids: pids} do
      browser = browser(dir, "chrome", fail_at("2.1"))

      assert export(dir, browser) ==
               {:error, "Slide 2, step 1: The browser #{browser} stopped with the exit status 3."}

      assert File.ls!(pids) != []
      assert_all_end(pids)
    end

    test "when the calling process stops", %{tmp_dir: dir, pids: pids} do
      browser = browser(dir)
      owner = start_owner(pids, fn -> export(dir, browser) end)

      Process.exit(owner, :kill)
      assert_all_end(pids)
    end
  end

  # The browser of slide 1 ends after the browser of slide 2. A directory has the name of
  # each PNG file, so the export cannot write a file, and its error names the first file.
  test "an export writes the PNG files in the order of the slides", %{tmp_dir: dir} do
    picture = Path.join(dir, "picture")
    File.write!(picture, <<0::128, 1920::32, 1080::32>>)

    for number <- 1..3, do: File.mkdir_p!(Path.join(dir, "png/slide-#{number}.png"))

    browser =
      browser(dir, "chrome", """
      for arg; do
        case "$arg" in --screenshot=*) file=${arg#--screenshot=} ;; esac
      done
      case "$arg" in
        *"#1.2")
          tries=0
          while [ ! -e "${file%/*}/slide-2.png" ] && [ "$tries" -lt 300 ]; do
            sleep 0.1
            tries=$((tries + 1))
          done ;;
      esac
      cp "#{picture}" "$file"
      exit
      """)

    assert {:error, "Couldn't write PNG file slide-1.png: " <> _reason} = export(dir, browser)
  end

  describe "the error after the timeout" do
    test "names the headless shell for a different browser", %{tmp_dir: dir} do
      browser = browser(dir, "chrome")

      assert Browser.command(browser, [], dir, timeout: 0) ==
               {:error,
                "The browser #{browser} did not end in 0 s. Give a different browser in " <>
                  "EXPRESSO_CHROMIUM, such as the headless shell of Playwright."}
    end

    test "does not name the headless shell when it is the browser", %{tmp_dir: dir} do
      shells = for name <- ["chrome-headless-shell", "headless_shell"], do: browser(dir, name)
      link = Path.join(dir, "link")
      File.ln_s!(hd(shells), link)

      for shell <- [link | shells] do
        assert Browser.command(shell, [], dir, timeout: 0) ==
                 {:error, "The browser #{shell} did not end in 0 s."}
      end
    end
  end
end
