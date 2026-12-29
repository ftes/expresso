# Dependencies

This page tells you the purpose of each dependency, how to act on an advisory, how to
update a dependency and how to update the icons.

## Purpose of each dependency

`deps/0` in `mix.exs` lists the dependencies with no comment. This table gives the purpose
of each one:

| Dependency | Purpose |
| --- | --- |
| `spark` | The DSL. |
| `shoddy` | Small functions for results, lists, maps and keyword lists. It comes from GitHub and not from Hex. |
| `floki`, `phoenix_html`, `temple` | The HTML of a document. |
| `mdex` | The Markdown in the notes of the speaker. See [MDEx](#mdex). |
| `esbuild` | The presenter bundle. See [The presenter script](presenter-script.md). |
| `eqrcode` | The matrix of a QR code. `Expresso.Element.QrCode` writes it as SVG. |
| `makeup` and each `makeup_*` package | The highlighting of a `code` element. Each lexer package registers its languages when its application starts. |
| `ex_doc` | The site of `mix docs`. See [ExDoc](#exdoc). |
| `ex_check` | `mix check`. See [The checks](checks.md). |
| `usage_rules` | The links to the rules of the dependencies. See [The rules of the dependencies for an AI agent](#rules-of-the-dependencies-for-an-ai-agent). |
| `sourceror` | The formatter of the DSL. `Spark.Formatter` and `mix spark.formatter` need it. |
| `stream_data` | The property tests. See [Property tests](unit-tests.md#property-tests). |
| `lazy_html` | The queries on the HTML in the unit tests. See [The HTML in a unit test](unit-tests.md#html-in-a-unit-test). |
| `playwright_ex` | The browser tests, the recorder of the GIFs in `tools/`, and `--check=browser`. See [The browser tests](browser-tests.md). |
| `zigler` | The GIF encoder of the recorder, a NIF in Zig. Zigler compiles it with the Zig of the toolchain. |
| `credo`, `doctor`, `dialyxir`, `sobelow` | The static analysis. |

`playwright_ex` is the Elixir client of the Playwright driver, which `package.json` pins.
The dependency is optional, so a project that uses Expresso adds it only for
`--check=browser`. The package holds the application `playwright`, so `mix.exs` names it
`:playwright` and gives `hex: :playwright_ex`. The package `playwright` on Hex is a
different library.

Add a row to this table for each new dependency. Do not write the purpose as a comment in
`mix.exs`.

## ExDoc

Zigler depends on zig_doc, which asks for ExDoc 0.39.1 exactly. zig_doc compiles with ExDoc
0.40 too, so `override: true` in `mix.exs` keeps that version. zig_doc needs ExDoc in each
environment that compiles Zigler. Therefore the dependency is present in `dev` and in
`test`.

## Audit of the dependencies

`mix hex.audit` fails for a dependency with a security advisory or a retirement on Hex.
Hex 2.5 added the advisories to this task, and they come from the same source as the
warnings of `mix deps.get`. The job `lint` runs it for each pull request.

`mix hex.audit` does not read Shoddy, because Shoddy comes from GitHub and not from Hex.
Shoddy has no dependency at run time, and the lockfile gives the commit of its `main`
branch. Read the new commits of Shoddy before you run `mix deps.update shoddy`.

Hex can publish an advisory after a merge. Therefore `.github/workflows/audit.yml` also
runs `mix hex.audit` on `main` each day, at 08:07 UTC. GitHub sends an email for a failed
scheduled run to the person who last changed the schedule. The workflow reads the versions
of Erlang and Elixir from `.tool-versions`, so it adds no place for a version.

Until September 2026, the project used `mix deps.audit` from the package `mix_audit`. Its
advisory source did not contain each advisory. Two times in that month, `mix deps.get`
reported advisories for mint, and `mix deps.audit` gave "No vulnerabilities found" for the
same lockfile. `mix hex.audit` reported the second group, so the project removed
`mix_audit`.

For an advisory, do these steps:

1. Read the advisory, and find the fixed version on its page.
2. Update the dependency with `mix deps.update <name>`, and run the checks.
3. If no fixed version exists, or the advisory does not apply, add its ID to
   `hex: [ignore_advisories: [...]]` in `project/0` of `mix.exs`. Give the reason in a
   comment. `mix help hex.audit` gives the form.

The job `lint` and the daily workflow use `mix deps.get --check-locked`. It fails when
`mix.lock` does not agree with `mix.exs`. Run `mix deps.get` on your machine, and commit
the new lockfile.

## Audit of the npm packages

`npm run audit` runs `npm audit`, which fails for a package of `package-lock.json` with a
security advisory. It reads only the lockfile, and it writes no file. Node runs Pele and
Temml from `priv/` when a deck renders, and the tests use Playwright. `mix hex.audit` does
not read these packages.

The audit covers the development dependencies too, so an advisory against a tool of the
tests also fails the check. The job `presenter` runs the audit for each pull request.
The daily workflow `.github/workflows/audit.yml` runs it on `main` in the job `npm`. That
job reads the version of Node from `.tool-versions`.

For an advisory, do these steps:

1. Read the advisory with `npm audit`, and find the fixed version on its page.
2. Change the version in `package.json`, and run `npm install`. For a package that a
   different package needs, run `npm audit fix`, which changes `package-lock.json`.
3. If the package is Pele or Temml, run `npm run vendor`, which copies the new version
   into `priv/`. `graph-tools.md` gives the other steps.
4. Run the checks, and commit `package.json` and `package-lock.json`.

If no fixed version exists, or the advisory does not apply, tell the maintainer. `npm audit`
has no list of advisories to ignore.

### Overrides

The `overrides` entry of `package.json` gives a version of a package that a different
package needs, when the range of that package does not permit the fixed version. Each entry
is a decision against an advisory. The entry for `glob` and `minimatch` holds for each
package, because c8 and StrykerJS both need them:

| Package | Version | Reason |
| --- | --- | --- |
| `glob` | 15.0.20 | `test-exclude` 8.0.0, which c8 needs, and `@stryker-mutator/tap-runner` 10.2.0 ask for `glob` 13. The first version without an advisory is 15.0.14, because of GHSA-w4g8-mp59-hhc3. |
| `minimatch` | 11.0.31 | `test-exclude` 8.0.0 and `@stryker-mutator/core` 10.2.0 ask for `minimatch` 10. The first version without an advisory is 11.0.25, because of GHSA-p9q2-3w37-w9wr. |
| `qs`, under `typed-rest-client` | 6.16.1 | `typed-rest-client` 2.3.1, which StrykerJS needs, asks for `qs` 6.15.1 exactly. That version has four advisories, for example GHSA-q8mj-m7cp-5q26, which 6.16.1 corrects. |

`npm test` and `npm run mutate` pass with these versions, and c8 counts the same files.
When a new version of a parent package permits the fixed versions, remove the entry.

## Dependency updates

`.github/dependabot.yml` tells Dependabot to open pull requests each week for three kinds
of dependency:

- The GitHub Actions of `.github/workflows/` and `.github/actions/`. One pull request
  holds each new version.
- The packages of `package.json`. One pull request holds the minor and the patch versions,
  and each major version gets its own pull request.
- The packages of `mix.exs` and `mix.lock`, with the same groups as npm.

Each commit message obeys Conventional Commits. The prefix is `ci:` for an action, and
`build(deps):` or `build(deps-dev):` for a package.

Dependabot does not open a major version of `@types/node`. That version follows the
Node.js of `.tool-versions`, and a change of the toolchain changes its four places
together. Dependabot does not change the toolchain.

The major and the minor version of `playwright_ex` follow Playwright: version 1.66.0 is for
the npm package `playwright` 1.66. Dependabot updates the two packages in two pull requests,
so merge these pull requests one after the other.

Dependabot does not open a minor or a major version of Zigler. Each minor version of
Zigler needs a new Zig, and Zigler 0.17 needs Zig 0.17.0. To use a new minor version of
Zigler, change the toolchain in its four places together.

The workflow runs each check for a pull request of Dependabot, as for each pull request.
Read the breaking changes of a major version before a merge. A new version of Playwright
also needs a new browser. The workflow installs it. A session with `EXPRESSO_CHROMIUM` uses
the Chromium of the container, and that Chromium can be older than the new version needs.

Thus a browser test can pass in a session and fail in the workflow. To use the browser of
the workflow, install the headless shell of the new version in a different directory:

```sh
PLAYWRIGHT_BROWSERS_PATH=/tmp/pw npx playwright install --only-shell chromium
EXPRESSO_CHROMIUM=$(ls /tmp/pw/chromium_headless_shell-*/chrome-headless-shell-linux64/chrome-headless-shell) mix test --only e2e
```

The directory keeps the browser of the container in its place.

## MDEx

MDEx makes the HTML of the notes of the speaker. It is a NIF in Rust, and it is different
from each other dependency in two ways:

- **The library comes from GitHub.** At the first compile, RustlerPrecompiled gets the
  library for the computer from a release of `leandrocp/mdex_native`, and it keeps it in
  its cache. `checksum-Elixir.MDExNative.Native.exs` of the package holds the checksum of
  each library. A computer with no way to GitHub cannot compile the dependency.
- **The dependency has `runtime: false`.** It is not an application of Expresso, so a
  release does not hold it. `Expresso.Notes` calls MDEx only when the module is available.
  `elixirc_options: [no_warn_undefined: [MDEx]]` in `mix.exs` stops the warning of the
  compiler for that call, and `plt_add_apps` gives the package to Dialyzer.

`docs/speaker-notes.md` gives the design, and its decision 2 tells why this dependency has
`runtime: false`.

## Rules of the dependencies for an AI agent

Some dependencies hold a file `usage-rules.md` with rules for an AI agent, such as Spark,
which makes the DSL. The dev dependency
[usage_rules](https://hexdocs.pm/usage_rules) writes a link to each file at the end of
`CLAUDE.md`, between the comments `usage-rules-start` and `usage-rules-end`. An agent then
reads the rules of a dependency before it uses the dependency.

- `usage_rules/0` in `mix.exs` gives the settings. The pattern `~r/.*/` takes each
  dependency with such a file, and `link: :markdown` writes a link and not the text. The
  files have more than 1400 lines. The pattern also takes a dependency that a later change
  adds.
- The package also gives its own rules, and rules for Elixir and for OTP.
- `mix usage_rules.sync --check` is a tool of `mix check` and a step of the job `lint`. It
  fails when the lines in `CLAUDE.md` are not current.
- Do not change the lines between the two comments by hand.

After a change to the dependencies, write the lines again:

```sh
mix deps.get
mix usage_rules.sync --yes
```

The package brings Igniter and six more packages to the lockfile. Each one is in the
environment `dev` only, so a release and a project that uses Expresso do not hold them.

Expresso gives its own rules to a project that uses it, in the file `usage-rules.md` of the
repository. See "Give an AI agent the rules of Expresso" in
`docs/how-to/render-a-deck-in-your-project.md`.

## Icons

`priv/icons/lucide.json` holds the Lucide icons, from the file `icon-nodes.json` of the npm
package `lucide-static`. `priv/icons/SOURCE` gives the version. Dependabot does not see the
file. To take a later version:

1. Run `npm pack lucide-static` in an empty directory, and unpack the archive.
2. Write `icon-nodes.json` into `priv/icons/lucide.json` with no white space.
3. Copy the `LICENSE` of the package into `priv/icons/LICENSE`.
4. Keep each name that the earlier file had. Lucide renames an icon, and the package still
   holds the SVG file of the old name. For each old name that `icon-nodes.json` does not
   have, find the icon with the same SVG file, and add the old name with its paths. A deck
   that uses the old name then does not break. Version 1.80.0 renamed 42 icons, such as
   `triangle-alert`, which is now `triangle-exclamation-point`.
5. Write the new version and the number of icons into `priv/icons/SOURCE` and
   `docs/reference/icon-element.md`.

`Expresso.Icon` reads the file at compile time, so `mix compile` takes the new icons.
