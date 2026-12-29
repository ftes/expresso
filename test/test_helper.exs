# The browser tests of `test/e2e/` need Node, the Playwright driver and a
# browser. `mix test --only e2e` runs them. The test of `test/dependency/` makes
# a project that takes Expresso as a dependency, and it needs the network.
# `mix test --only dependency` runs it. `docs/development/browser-tests.md` and
# `docs/development/dependency-test.md` give the setup of each. The tests with
# the tags `:graphviz`, `:d2` and `:mermaid` run a tool that draws a graph, and
# the tests with the tag `:temml` run Temml in Node.
# `mix test --only graphviz --only d2 --only mermaid --only temml` runs them,
# and `docs/development/graph-tools.md` tells how to install the tools.
ExUnit.start(exclude: [:e2e, :dependency, :graphviz, :d2, :mermaid, :temml])

# Some tests compile the same deck file more than one time, and
# `mix test --repeat-until-failure` compiles each module again. Elixir then
# writes a warning about the new definition to the global standard error. An
# async test that captures the standard error removes the name
# `:standard_error` for a moment, and a write in that moment raises. The option
# stops the warning, as it does in `Expresso.Watch` for each render.
Code.put_compiler_option(:ignore_module_conflict, true)

# Playwright logs two debug messages for each call. A run of the browser tests
# makes thousands of calls, and the messages hide the result of a test.
Logger.put_application_level(:playwright, :info)
