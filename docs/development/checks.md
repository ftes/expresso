# Checks

This page lists the checks of the project, and tells you what each check needs.

```sh
mix check                      # each tool below, Dialyzer, Doctor, ex_doc and unused_deps
mix compile --warnings-as-errors
mix format --check-formatted
mix credo
mix sobelow --exit --skip
mix hex.audit                  # the advisories and the retirements of the dependencies
mix usage_rules.sync --check   # the links to the rules of the dependencies, see dependencies.md
mix test
mix test --only e2e            # the browser tests, see browser-tests.md
mix test --only dependency     # Expresso as a dependency, see dependency-test.md
mix test --only graphviz --only d2 --only mermaid --only temml   # the graph tools and Temml, see graph-tools.md
npm run check                  # tsc, the type check of the presenter script
npm run lint                   # oxlint, see presenter-script.md
npm run format:check           # prettier --check
npm test                       # the tests and the coverage of the presenter script
npm run audit                  # npm audit, the advisories of the npm packages, see dependencies.md
npm run check:vendor           # the copies of Pele and Temml in priv/, see graph-tools.md
```

Each command above passes, and `mix check` passes as a whole. `mix doctor` passes with a
doc coverage, a spec coverage and a moduledoc coverage of 100 percent. Doctor reads the
source and not the compiled modules, so the functions that `use Spark.Dsl` and
`use Temple.Component` write do not count. Each public function that you write needs a
`@doc` and a `@spec`, and each struct needs a `@type t`.

Each result above comes from Erlang/OTP 29.2, Elixir 1.20.5 and Zig 0.16.0, which
`.tool-versions` gives. The Nix shell, a remote session and the workflow each give these
versions. Therefore a check that passes in a session also passes on your machine and in the
workflow.

`mix check` also runs the browser tests, the tests of the graph tools and the dependency
test. The tests of the graph tools need Graphviz, D2 and Node, see `graph-tools.md`.
Therefore `mix check` needs Node, the Chromium of Playwright and Zig. It also runs the six
`npm` commands, so it needs `npm install` first. The hook runs `npm install` in a remote
session. `mix hex.audit` and `npm run audit` need the network.

The browser tests start after the unit tests. The dependency test
starts after the browser tests. `.check.exs` gives `retry: false`, so each run
of `mix check` runs each tool. In the retry mode, a run after a failure runs only the
failed tools. A failed tool with a dependency that does not run is then skipped, and a
skipped tool does not fail the run.

## Warnings in `mix test`

A warning of the compiler makes `mix test` fail. `mix.exs` gives this rule to each run of
`mix test`: each tag filter, each partition, `mix check` and the workflow. You do not type
a flag. Two settings make the rule:

| Setting in `mix.exs` | Effect |
| --- | --- |
| The compiler option `warnings_as_errors` in the test environment | The compile of `lib/`, `tools/` and `test/support/` stops at a warning, and no test runs. The next run stops at the same warning, also when no file changed. |
| The alias `test: "test --warnings-as-errors"` | A warning during the load of `test/test_helper.exs` and of the test files makes the run fail after the tests. The exit status is 1, or 3 when a test also fails. |

The development environment does not get the compiler option, so `mix compile` and
`mix expresso` still write a warning and continue. `mix compile --warnings-as-errors`
examines that environment.

These warnings make `mix test` fail:

- A warning of the compiler in a file of `lib/`, `tools/` or `test/support/`.
- A warning of the compiler in a test file, such as an unused variable or a call to a
  deprecated function.
- A warning of a Spark verifier for a deck module of a test file, such as a theme with
  too little contrast.
- A warning of `IO.warn/1` or of `Code.eval_string/1` in the body of a test module, outside
  a test.

These warnings do not make `mix test` fail:

- A warning of code that a test compiles or evaluates, such as with
  `Code.compile_string/1`, `Code.eval_string/1` or `Expresso.Builder.deck/2`.
- A warning of `IO.warn/1` in a test, such as a deprecation warning of Elixir or of a
  dependency at run time.
- A message of `Logger` at the level `warning`.

Mix counts only the warnings of the compile and of the load of the test files. A warning
in a test goes to the standard error, and ExUnit does not count it. Make sure that the
output of `mix test` has no such warning either. Correct the cause, or capture the warning
in the test and assert its text:

- Use `Code.with_diagnostics/2` for a warning of the compiler.
- Use `ExUnit.CaptureIO.with_io/2` for a warning that goes to the standard error, such as
  the warning of a verifier.

`test/e2e/dim_test.exs` makes a deck that gives a warning with `Expresso.Builder` in its
test, because a DSL module of a test file would make the run fail.
`test/e2e/check_test.exs` asserts the warning of each deck file that it checks.

A run that fails only for a warning records no failed test. Therefore
`mix test --failed` does not run it again.

## A commit with only Markdown files

A commit that changes only Markdown files does not need each check. Run these commands
for it:

```sh
mix docs                       # the links and the names of the documents
mix test                       # some tests compile the code blocks of the documents
mix usage_rules.sync --check   # the links at the end of CLAUDE.md
```

`Expresso.ExamplesTest`, `Expresso.GuideCodeTest` and `Expresso.ElementPagesTest` read the
guides and the reference pages, so a change to a document can make a unit test fail. Add
`mix test --only graphviz --only d2 --only mermaid --only temml` when the commit changes
`docs/reference/diagram-element.md` or `docs/reference/math-element.md`, because those
tests render the code blocks of the two pages.

The workflow still runs each job for such a commit.

## Flaky tests

A flaky test passes in one run and fails in a different run of the same code. To find one,
run a suite again and again:

```sh
mix test --repeat-until-failure 30                # the unit tests, in one VM
mix test --only e2e --repeat-until-failure 20     # the browser tests, in one VM
for i in $(seq 30); do mix test || break; done    # the unit tests, in a new VM each time
```

A run without `--seed` gets a new seed, so each run has a new order of the tests and new
values for the property tests. The output of each run gives its seed, and
`mix test --seed <seed>` gives the same run again. Run two suites at the same time, so that
each suite gets the load of a run of `mix check`.

The tests of the presenter script run in a fixed order in each file. Each file
`assets/test/main_*.test.ts` loads `main.ts` one time, and each test uses the page of the
test before it. Therefore use `node --test --test-randomize` only for the other files.

The standard error is global. When an async test captures it with `capture_io(:stderr, ...)`,
ExUnit removes the name `:standard_error` for a moment. A write from a different test in that
moment raises `the device does not exist`. Therefore an async test must not write to the
standard error outside a capture. `test/test_helper.exs` sets the compiler option
`:ignore_module_conflict`, so a second compile of a module writes no warning.
