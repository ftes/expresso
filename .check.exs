# The configuration of `mix check`. `docs/development/checks.md` gives each tool.

[
  # In the retry mode, `mix check` runs only the tools that failed in the last
  # run. A tool with a dependency that does not run is then skipped, and a skipped
  # tool does not fail the run. Therefore each run of `mix check` runs each tool.
  retry: false,
  tools: [
    {:compiler, "mix compile --warnings-as-errors"},
    {:sobelow, "mix sobelow --exit --skip"},

    # The security advisories and the retirements of the dependencies on Hex.
    {:hex_audit, "mix hex.audit"},

    # The security advisories of the npm packages in `package-lock.json`, such
    # as Pele and Temml, which Node runs when a deck renders.
    {:npm_audit, "npm run audit"},

    # The copies of Pele and Temml in `priv/`. The tool fails when a copy is not
    # the same as the file in `node_modules`, such as after Dependabot changes
    # the version in `package.json`. `npm run vendor` copies the files again.
    {:vendor, "npm run check:vendor"},

    # The links to the rules of the dependencies at the end of `CLAUDE.md`.
    # The tool fails when `mix usage_rules.sync` would change the file, such
    # as after a new dependency with a file `usage-rules.md`.
    {:usage_rules, "mix usage_rules.sync --check"},

    # The presenter script in TypeScript: the type check, the lint, the format
    # and the tests of `assets/test`, with the coverage floor of `c8`. They need
    # Node and `npm install`, as the browser tests do.
    # `docs/development/presenter-script.md` gives the details.
    {:tsc, "npm run check"},
    {:oxlint, "npm run lint"},
    {:prettier, "npm run format:check"},
    {:node_test, "npm test"},

    # The browser tests. They start after the unit tests, so fewer tools use the
    # processor while a browser test waits for the page.
    {:e2e, "mix test --only e2e", deps: [:ex_unit]},

    # The tests that run a tool that draws a graph: Graphviz, D2, and Pele in
    # Node for Mermaid. `docs/development/graph-tools.md` tells how to install
    # each tool.
    {:graph, "mix test --only graphviz --only d2 --only mermaid --only temml", deps: [:ex_unit]},

    # The test of Expresso as a dev dependency of a project. It fetches the
    # dependencies of that project, so it needs the network.
    {:dependency, "mix test --only dependency", deps: [:e2e]}
  ]
]
