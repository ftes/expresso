defmodule Expresso.Check.Browser do
  @moduledoc """
  Runs the layout check and the accessibility check of a document in a headless browser

  `--check=layout` and `--check=a11y` need Chrome or Chromium. The function
  `find/1` finds the browser, and `find_axe/2` finds axe-core for
  `--check=a11y`. `run/3` writes a copy of the document to a temporary
  directory, with axe-core in it for `--check=a11y`. The browser opens the copy
  with `?check` or `?check=a11y`, and it writes the document to its standard
  output after the check. The script of the page writes the result into an
  element `check-result`. `assets/src/check.ts` gives the rules.

  A browser can reserve a part of the window. Therefore `run/3` first opens a
  small page that writes its size, and it makes the window larger by the
  difference. A Chrome window is not narrower than 500 px, so `run/3` returns
  an error when the page does not get the requested size.
  """

  @typedoc """
  The result of the page: the size, the problems of the layout and the violations of axe-core

  `layout` ends with the error that stopped the check, if there is one.
  """
  @type result :: %{
          width: pos_integer(),
          height: pos_integer(),
          layout: [String.t()],
          accessibility: [map()] | nil
        }

  # The names of Chrome and Chromium on Linux and on macOS, in the order of
  # the search. Chrome comes first: on Ubuntu, `chromium` can be a command
  # that installs a snap, and that command does not end. The search skips
  # such a command.
  @names ~w(google-chrome google-chrome-stable chrome chrome-headless-shell headless_shell chromium chromium-browser)
  @mac_paths [
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Chromium.app/Contents/MacOS/Chromium"
  ]

  # The browsers of Playwright, in a directory of its browsers. The headless
  # shell comes first, because it starts faster. The names of the files
  # changed in Playwright 1.57, so each browser has an old and a new pattern.
  @playwright [
    "chromium_headless_shell-*/chrome-headless-shell-*/chrome-headless-shell",
    "chromium_headless_shell-*/chrome-linux/headless_shell",
    "chromium_headless_shell-*/chrome-mac*/headless_shell",
    "chromium-*/chrome-linux*/chrome",
    "chromium-*/chrome-mac*/*.app/Contents/MacOS/*"
  ]

  # The directories of the browsers of Playwright on Linux and on macOS,
  # without `PLAYWRIGHT_BROWSERS_PATH`.
  @playwright_caches ["~/.cache/ms-playwright", "~/Library/Caches/ms-playwright"]

  @width 1920
  @height 1080

  # The time in the page that the check can use. The browser advances this
  # time only when the page waits, so a slow computer does not make the check
  # fail.
  @budget 600_000

  # The time in milliseconds that a run of the browser can take. A browser
  # that does not end in this time is stopped, so a browser that waits for
  # ever does not stop the command. The small page of the size needs less.
  @probe_timeout 30_000
  @timeout 600_000

  # The names of the headless shell: the first since Playwright 1.57, and the
  # second before it.
  @headless_shells ["chrome-headless-shell", "headless_shell"]

  # The script that starts the browser. The browser writes its own log to the
  # standard error, and the script drops that log, so the output of the command
  # holds only the document.
  #
  # The standard input of the script is a pipe from the port, and a process in
  # the background reads it. The pipe closes when the port closes: after the
  # exit of the browser, after the timeout, and when the calling process or the
  # VM stops. The process in the background then sends SIGKILL to its process
  # group. Erlang starts each program of a port in a new process group, so that
  # group holds only the browser, its child processes and this process.
  #
  # `exec` gives the process id of the script to the browser, so the port gets
  # the exit status of the browser.
  @script ~S"""
  exec 3<&0 2>/dev/null
  { read -r _line <&3; kill -9 "-$$"; } >/dev/null &
  exec "$0" "$@" 3<&-
  """

  @doc """
  Find Chrome or Chromium

  The variable `EXPRESSO_CHROMIUM` in `env` gives the path of the browser.
  Without it, the function looks in this sequence:

  1. The browsers of Playwright, as `playwright/1` finds them. The headless
     shell starts fast, and it gives the page its size exactly.
  2. Each usual name of the browser on the `PATH`. Chrome comes before
     Chromium. The function skips a command that installs a snap, such as
     `chromium` on Ubuntu, because that command does not end.
  3. The usual places of Chrome and Chromium on macOS.

  The error names `need`, the option that needs the browser, and `guide`,
  the document that tells how to install it. Without them, the error is the
  error of `--check`.
  """
  @spec find(%{String.t() => String.t()}, String.t(), Path.t()) ::
          {:ok, Path.t()} | {:error, String.t()}
  def find(
        env \\ System.get_env(),
        need \\ "This level of --check needs",
        guide \\ "docs/how-to/check-a-deck.md"
      ) do
    case env["EXPRESSO_CHROMIUM"] do
      nil -> search(env, need, guide)
      path -> given(path)
    end
  end

  defp given(path) do
    if File.regular?(path),
      do: {:ok, path},
      else: {:error, "EXPRESSO_CHROMIUM gives #{path}, and that file does not exist."}
  end

  defp search(env, need, guide) do
    found =
      playwright(env) ||
        Enum.find_value(@names, &on_path/1) ||
        Enum.find(@mac_paths, &File.regular?/1)

    if found,
      do: {:ok, found},
      else:
        {:error,
         "#{need} Chrome or Chromium. Install one of them, or give its " <>
           "path in EXPRESSO_CHROMIUM. #{guide} tells how."}
  end

  # A command on the `PATH` that is not a command of snap.
  defp on_path(name) do
    case System.find_executable(name) do
      nil -> nil
      path -> if snap?(path), do: nil, else: path
    end
  end

  @doc """
  Return true for a command that runs or installs a snap

  A command of a snap is a link to `/usr/bin/snap`, or a short script that
  names `snap`, as `chromium-browser` on Ubuntu is.
  """
  @spec snap?(Path.t()) :: boolean()
  def snap?(path) do
    real = real_path(path)

    Path.basename(real) == "snap" or String.starts_with?(real, "/snap/") or
      script_of_snap?(real)
  end

  # The path comes from the `PATH`, and the function reads only its start.
  # sobelow_skip ["Traversal"]
  defp script_of_snap?(path) do
    case File.open(path, [:read, :binary], &IO.binread(&1, 4096)) do
      {:ok, "#!" <> _rest = head} -> head =~ ~r/\bsnap\b/
      _other -> false
    end
  end

  # The path of a file after each symbolic link.
  defp real_path(path, links \\ 0)
  defp real_path(path, 20), do: path

  defp real_path(path, links) do
    case File.read_link(path) do
      {:ok, target} -> real_path(Path.expand(target, Path.dirname(path)), links + 1)
      {:error, _reason} -> path
    end
  end

  @doc """
  Return the path of a browser of Playwright, or `nil`

  The variable `PLAYWRIGHT_BROWSERS_PATH` in `env` gives the directory of the
  browsers, as for Playwright. Without it, the function looks in the cache of
  Playwright on Linux and on macOS. It prefers the headless shell, and the
  latest version of each browser, by the integer of its revision.
  """
  @spec playwright(%{String.t() => String.t()}) :: Path.t() | nil
  def playwright(env \\ System.get_env()) do
    directories =
      case env["PLAYWRIGHT_BROWSERS_PATH"] do
        path when path in [nil, "", "0"] -> @playwright_caches
        path -> [path]
      end

    Enum.find_value(@playwright, fn pattern ->
      Enum.find_value(directories, &latest(Path.expand(&1), pattern))
    end)
  end

  # The browser of the pattern in the directory with the largest revision, or
  # `nil`.
  defp latest(root, pattern) do
    root
    |> Path.join(pattern)
    |> Path.wildcard()
    |> Enum.filter(&File.regular?/1)
    |> Enum.max_by(&revision(&1, root), fn -> nil end)
  end

  # The revision of a browser of Playwright, such as 1194 for
  # `chromium_headless_shell-1194/...`. `Path.wildcard/1` sorts the paths as
  # text, so `-999` comes after `-1194`. The integer of the revision gives the
  # correct sequence.
  defp revision(path, root) do
    [top | _rest] = path |> Path.relative_to(root) |> Path.split()

    case Regex.run(~r/-(\d+)$/, top, capture: :all_but_first) do
      [number] -> {String.to_integer(number), path}
      nil -> {-1, path}
    end
  end

  @doc """
  Find the file `axe.min.js` of axe-core

  The variable `EXPRESSO_AXE` in `env` gives the path of the file. Without it,
  the function looks for `node_modules/axe-core/axe.min.js` in each directory
  of `directories`, in each parent of them, and in the directory of
  `Expresso.Check.Tools`.
  """
  @spec find_axe([Path.t()], %{String.t() => String.t()}) ::
          {:ok, Path.t()} | {:error, String.t()}
  def find_axe(directories, env \\ System.get_env()) do
    case env["EXPRESSO_AXE"] do
      nil -> search_axe(directories, env)
      path -> given_axe(path)
    end
  end

  defp given_axe(path) do
    if File.regular?(path),
      do: {:ok, path},
      else: {:error, "EXPRESSO_AXE gives #{path}, and that file does not exist."}
  end

  defp search_axe(directories, env) do
    found =
      directories
      |> places(env)
      |> Enum.map(&Path.join(&1, "node_modules/axe-core/axe.min.js"))
      |> Enum.find(&File.regular?/1)

    if found,
      do: {:ok, found},
      else:
        {:error,
         "--check=a11y needs axe-core. Run `mix expresso --install-check-tools`. You can " <>
           "also run `npm install --save-dev axe-core` in the directory of the deck, or give " <>
           "the path of axe.min.js in EXPRESSO_AXE. docs/how-to/check-a-deck.md tells how."}
  end

  @doc """
  Return the directories where the check looks for `node_modules`

  The list holds each directory of `directories`, then each parent of them,
  and then the directory of `Expresso.Check.Tools.directory/1`. Thus a
  directory of `directories` comes before the parent of a different one.

      iex> Expresso.Check.Browser.places(["/a/b", "/c"], %{"EXPRESSO_TOOLS" => "/t"})
      ["/a/b", "/c", "/a", "/", "/t"]
  """
  @spec places([Path.t()], %{String.t() => String.t()}) :: [Path.t()]
  def places(directories, env \\ System.get_env()) do
    expanded = Enum.map(directories, &Path.expand/1)

    (expanded ++ Enum.flat_map(expanded, &ancestors/1))
    |> Kernel.++([Expresso.Check.Tools.directory(env)])
    |> Enum.uniq()
  end

  @doc false
  @spec ancestors(Path.t()) :: [Path.t()]
  def ancestors(directory) do
    case Path.dirname(directory) do
      ^directory -> [directory]
      parent -> [directory | ancestors(parent)]
    end
  end

  @doc """
  Run the check of the page on a document in the browser, and return the result

  With `axe`, the path of `axe.min.js`, the page also runs axe-core. The
  function returns an error when the browser does not start, or when the page
  writes no result. The option `:probe_timeout` gives the time in
  milliseconds for the small page of the size, 30 000 by default, and
  `:timeout` gives the time for the check, 600 000 by default. The option
  `:scheme`, `:light` or `:dark`, shows that variant of a theme with two
  variants, with `?scheme=` in the address. The option `:size`, such as
  `{1280, 720}`, gives the size of the page, and it is `{1920, 1080}` by
  default. The option `:files` holds the copy of each file of an element with
  `external true`, from `Expresso.MediaFiles.collect/2`, and the function
  writes each copy next to the private document.
  """
  @spec run(String.t(), Path.t(), Path.t() | nil, keyword()) ::
          {:ok, result()} | {:error, String.t()}
  # sobelow_skip ["Traversal"]
  def run(html, browser, axe \\ nil, opts \\ []) do
    private_dir = Expresso.PrivateDir.open!("check")
    directory = private_dir.path

    try do
      page = Path.join(directory, "deck.html")
      File.write!(page, with_axe(html, axe))
      :ok = Expresso.MediaFiles.write(Keyword.get(opts, :files, []), page)
      url = "file://#{page}?" <> if(axe, do: "check=a11y", else: "check")
      url = scheme(url, Keyword.get(opts, :scheme))

      timeouts = {
        Keyword.get(opts, :probe_timeout, @probe_timeout),
        Keyword.get(opts, :timeout, @timeout)
      }

      measure(browser, url, directory, Keyword.get(opts, :size, {@width, @height}), timeouts)
    after
      Expresso.PrivateDir.close(private_dir)
    end
  end

  @doc """
  Add the variant of a theme to the address of a page

      iex> Expresso.Check.Browser.scheme("file:///d.html?check", :dark)
      "file:///d.html?check&scheme=dark"
      iex> Expresso.Check.Browser.scheme("file:///d.html?check", nil)
      "file:///d.html?check"
  """
  @spec scheme(String.t(), :light | :dark | nil) :: String.t()
  def scheme(url, nil), do: url
  def scheme(url, scheme), do: "#{url}&scheme=#{scheme}"

  @doc """
  Put axe-core into a document before the end of its `body`

  `axe` is the path of `axe.min.js`, or `nil` for no change. A `</script` in
  the source of axe-core would close the element, so it gets a backslash,
  which JavaScript reads as the same text. `Expresso.Check.Session` also
  calls this function.
  """
  @spec with_axe(String.t(), Path.t() | nil) :: String.t()
  def with_axe(html, nil), do: html

  # sobelow_skip ["Traversal"]
  def with_axe(html, axe) do
    source = axe |> File.read!() |> String.replace("</script", "<\\/script")
    [head, tail] = split_last(html, "</body>")
    IO.iodata_to_binary([head, "<script>", source, "</script></body>", tail])
  end

  defp split_last(text, pattern) do
    case :binary.matches(text, pattern) do
      [] ->
        [text, ""]

      matches ->
        {start, length} = List.last(matches)

        [
          binary_part(text, 0, start),
          binary_part(text, start + length, byte_size(text) - start - length)
        ]
    end
  end

  # Find the size of the window that gives a page of the size. A small page
  # writes its size, and the window grows by the difference. Then run the
  # check one time in a window of that size.
  # sobelow_skip ["Traversal"]
  defp measure(browser, url, directory, size, {probe_timeout, timeout}) do
    with {:ok, window} <- window(browser, directory, size, probe_timeout),
         {:ok, dom} <- browse(browser, url, directory, window, timeout),
         {:ok, page} <- result(dom),
         do: same_size(page, size, browser)
  end

  @doc """
  Find the size of the window that gives a page of a size

  The browser opens a small page in `directory`, in a window of `size`. The
  page writes its own size, and the function returns the size of the window
  with the difference. `timeout` is the time in milliseconds for the browser.
  """
  @spec window(Path.t(), Path.t(), {pos_integer(), pos_integer()}, pos_integer()) ::
          {:ok, {integer(), integer()}} | {:error, String.t()}
  # sobelow_skip ["Traversal"]
  def window(browser, directory, {width, height} = size, timeout \\ @probe_timeout) do
    probe = Path.join(directory, "size.html")

    File.write!(
      probe,
      "<body><script>document.body.dataset.size = innerWidth + \" \" + innerHeight</script></body>"
    )

    with {:ok, dom} <- browse(browser, "file://#{probe}", directory, size, timeout),
         [w, h] <- Regex.run(~r/data-size="(\d+) (\d+)"/, dom, capture: :all_but_first) do
      {:ok, {2 * width - String.to_integer(w), 2 * height - String.to_integer(h)}}
    else
      {:error, _message} = error -> error
      nil -> {:error, "The browser #{browser} did not run the script of a page."}
    end
  end

  @doc """
  Return the result when the page has the requested size, or an error

  A Chrome window is not narrower than 500 px, so Chrome can give a page that
  is larger than the size of `--size`. The values of such a check come from
  the wrong size, so the function returns an error. The headless shell gives
  each size.

      iex> page = %{width: 1920, height: 1080, layout: [], accessibility: nil}
      iex> Expresso.Check.Browser.same_size(page, {1920, 1080}, "chrome")
      {:ok, %{width: 1920, height: 1080, layout: [], accessibility: nil}}
      iex> page = %{width: 500, height: 667, layout: [], accessibility: nil}
      iex> {:error, message} = Expresso.Check.Browser.same_size(page, {375, 667}, "chrome")
      iex> message
      "The browser chrome made a page of 500 × 667, and not of 375 × 667. Chrome cannot " <>
        "make a page narrower than 500 px. Use the headless shell of Playwright in " <>
        "EXPRESSO_CHROMIUM, or a larger --size."
  """
  @spec same_size(result(), {pos_integer(), pos_integer()}, Path.t()) ::
          {:ok, result()} | {:error, String.t()}
  def same_size(%{width: width, height: height} = page, {width, height}, _browser),
    do: {:ok, page}

  def same_size(page, {width, height}, browser) do
    {:error,
     "The browser #{browser} made a page of #{page.width} × #{page.height}, and not of " <>
       "#{width} × #{height}. Chrome cannot make a page narrower than 500 px. Use the " <>
       "headless shell of Playwright in EXPRESSO_CHROMIUM, or a larger --size."}
  end

  defp browse(browser, url, directory, {width, height}, timeout) do
    command(
      browser,
      [
        "--window-size=#{width},#{height}",
        "--virtual-time-budget=#{@budget}",
        "--dump-dom",
        url
      ],
      directory,
      timeout: timeout
    )
  end

  @doc """
  Return the arguments that set the sandbox of the browser

  The browser starts with its sandbox. The function returns
  `["--no-sandbox"]` only when `EXPRESSO_NO_SANDBOX` in `env` is `1` or
  `true`, in lower case or in upper case. Each other value, and a missing
  variable, keep the sandbox.

  ## Examples

      iex> Expresso.Check.Browser.sandbox_args(%{"EXPRESSO_NO_SANDBOX" => "1"})
      ["--no-sandbox"]
      iex> Expresso.Check.Browser.sandbox_args(%{"EXPRESSO_NO_SANDBOX" => "TRUE"})
      ["--no-sandbox"]
      iex> Expresso.Check.Browser.sandbox_args(%{"EXPRESSO_NO_SANDBOX" => "0"})
      []
      iex> Expresso.Check.Browser.sandbox_args(%{})
      []
  """
  @spec sandbox_args(%{String.t() => String.t()}) :: [String.t()]
  def sandbox_args(env) do
    case env["EXPRESSO_NO_SANDBOX"] do
      value when is_binary(value) ->
        if String.downcase(value) in ["1", "true"], do: ["--no-sandbox"], else: []

      _ ->
        []
    end
  end

  @doc """
  Run the headless browser with arguments, and return its standard output

  The function gives the browser the arguments that each run needs, such as
  `--headless`, and then `args`. `directory` holds the profile of the
  browser. The option `:profile` gives the name of that profile, so two runs
  at the same time do not use the same profile. The option `:timeout` is the
  time in milliseconds that the run can take, 600 000 by default. A browser
  that does not end in this time is stopped, and the function returns an
  error. The browser and its child processes also stop when the calling process
  or the VM stops. The option `:env` gives the environment, `System.get_env/0`
  by default. `sandbox_args/1` tells how the environment changes the arguments.
  """
  @spec command(Path.t(), [String.t()], Path.t(), keyword()) ::
          {:ok, binary()} | {:error, String.t()}
  def command(browser, args, directory, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @timeout)
    profile = Keyword.get(opts, :profile, "profile")

    env = Keyword.get_lazy(opts, :env, &System.get_env/0)

    args =
      [
        "--headless",
        "--disable-gpu",
        "--hide-scrollbars",
        "--mute-audio",
        "--no-first-run",
        "--user-data-dir=#{Path.join(directory, profile)}"
      ] ++ sandbox_args(env) ++ args

    port =
      Port.open({:spawn_executable, System.find_executable("sh")}, [
        :binary,
        :exit_status,
        args: ["-c", @script, browser | args]
      ])

    deadline = System.monotonic_time(:millisecond) + timeout
    collect(port, %{browser: browser, deadline: deadline, timeout: timeout}, [])
  end

  # Read the output of the browser until it exits, or until the time ends.
  defp collect(port, run, output) do
    wait = max(run.deadline - System.monotonic_time(:millisecond), 0)

    receive do
      {^port, {:data, data}} ->
        collect(port, run, [output, data])

      {^port, {:exit_status, 0}} ->
        {:ok, IO.iodata_to_binary(output)}

      {^port, {:exit_status, status}} ->
        {:error, "The browser #{run.browser} stopped with the exit status #{status}."}
    after
      wait ->
        stop(port)

        {:error,
         "The browser #{run.browser} did not end in #{div(run.timeout, 1000)} s." <>
           advice(run.browser)}
    end
  end

  # Close the port, so the script stops the browser. A browser that exits at
  # this moment closes the port first. `Port.close/1` then raises
  # `ArgumentError`, and the function ignores it.
  defp stop(port) do
    Port.close(port)
    :ok
  rescue
    ArgumentError -> :ok
  end

  # The advice after the timeout. It has no use when the browser is a headless
  # shell, or a link to one.
  defp advice(browser) do
    names = [Path.basename(browser), Path.basename(real_path(browser))]

    if Enum.any?(names, &(&1 in @headless_shells)),
      do: "",
      else:
        " Give a different browser in EXPRESSO_CHROMIUM, such as the headless shell of " <>
          "Playwright."
  end

  # The element of the result. The presenter script holds the text
  # `id="check-result"` too, so the pattern starts at the tag.
  @result ~r/<script[^>]*\bid="check-result"[^>]*>(.*?)<\/script>/s

  @doc """
  Read the result of the page from the document that the browser writes

      iex> dom = ~s(<body><script type="application/json" id="check-result">) <>
      ...>   ~s({"width":1920,"height":1080,"layout":[],"accessibility":null}</script></body>)
      iex> Expresso.Check.Browser.result(dom)
      {:ok, %{width: 1920, height: 1080, layout: [], accessibility: nil}}
  """
  @spec result(String.t()) :: {:ok, result()} | {:error, String.t()}
  def result(dom) do
    case Regex.run(@result, dom, capture: :all_but_first) do
      [json] -> decode(json)
      nil -> no_result()
    end
  end

  @doc """
  Read the JSON of the element `check-result`

  An error in the script of the page stops the check. The page then writes the
  text of the error in `error`, and the function adds it after the problems of
  the layout.

      iex> Expresso.Check.Browser.decode(~s({"width":1920,"height":1080,"layout":["x"],"accessibility":[]}))
      {:ok, %{width: 1920, height: 1080, layout: ["x"], accessibility: []}}
      iex> Expresso.Check.Browser.decode(
      ...>   ~s({"width":1920,"height":1080,"layout":["x"],"accessibility":null,"error":"Error: e"})
      ...> )
      {:ok,
       %{width: 1920, height: 1080, layout: ["x", "The check stopped: Error: e"], accessibility: nil}}
  """
  @spec decode(String.t()) :: {:ok, result()} | {:error, String.t()}
  def decode(json) do
    case JSON.decode(json) do
      {:ok, %{"width" => width, "height" => height, "layout" => layout} = value} ->
        {:ok,
         %{
           width: width,
           height: height,
           layout: layout ++ stopped(value["error"]),
           accessibility: value["accessibility"]
         }}

      _other ->
        no_result()
    end
  end

  defp stopped(error) when is_binary(error), do: ["The check stopped: #{error}"]
  defp stopped(_none), do: []

  defp no_result,
    do:
      {:error,
       "The page wrote no result. The script of the deck stopped, or the check did not " <>
         "end in the time of the browser."}
end
