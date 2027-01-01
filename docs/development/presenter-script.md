# Presenter script

This page tells you how to build and test the presenter script in TypeScript, and how to
run its type check and its lint.

`docs/typescript.md` gives the design. The parts are:

- `assets/src/program.ts` — reads the program of the presenter that the renderer writes.
  It examines no value.
- `assets/src/schema.ts` — the type and the decoder of each value that Elixir writes for
  the script, and the constants of the script, such as `ELEMENT_KINDS`.
  `Expresso.Test.SchemaWriter` writes it. Do not change it by hand. "Schema of the
  presenter" below tells how to write it again.
- `assets/src/decode.ts` — the functions that make the decoders of `schema.ts`.
- `assets/src/interpreter.ts` — runs the program for each key, click and swipe.
- `assets/src/state.ts` — the state of the presenter, the messages between the windows,
  the side of a click and the direction of a swipe.
- `assets/src/dom.ts` — the code that reads the document and writes to it.
- `assets/src/main.ts` — the entry, which esbuild bundles.
- `assets/src/layout.ts` — the layout check of `?check` in the address.
- `assets/src/check.ts` — axe-core for `?check=a11y`, and the result for
  `mix expresso --check`.
- `assets/src/deck.ts` — the list of the steps of the deck.
- `assets/src/speaker.ts` — the texts of the speaker view.
- `assets/src/search.ts` — the search of the list of keys.
- `assets/src/scheme.ts` — the variant of a theme with a light and a dark variant.
- `assets/src/morph.ts` — the morph between two slides.
- `assets/src/chart.ts` — the numbers that count, of a chart and of a stat.
- `assets/src/media.ts`, `assets/src/video.ts` and `assets/src/audio.ts` — the media of the
  video element and of the audio element.
- `assets/src/embed.ts` — the frames of the embed element.
- `assets/src/assets.ts` — copies each large file back into the elements that
  `Expresso.Assets` gave a reference.
- `assets/test/interpreter.test.ts` — the test that runs the fixtures of the Elixir
  interpreter. "Fixtures of the interpreter" below tells how to write them again.
- `assets/test/interpreter_property.test.ts` — the property tests of the TypeScript
  interpreter. They run random events on the fixture decks, and they make sure that each
  state stays inside the deck.
- `assets/test/validate.ts` — examines a program of the presenter and a list of the
  steps with the decoders of `schema.ts`. `assets/test/program.test.ts` and
  `assets/test/deck.test.ts` run it on each program and each list of the fixture file.
- `assets/test/state.test.ts` — the example tests of the state.
- `assets/test/state_property.test.ts` and `assets/test/speaker_property.test.ts` — the
  property tests of the state and of the speaker view texts.
- `assets/test/property.ts` — `RUNS`, the number of runs of each property.
- `assets/test/nth.ts` — the item at an index, for the tests.
- `assets/test/browser_types.test.ts` — makes sure that the options of the bundle refuse
  a global of Node.
- `assets/test/files.test.ts` — makes sure that each file of `assets/test` that imports
  `node:test` has a name that ends in `.test.ts`.
- `assets/tsconfig.json` — the options of the type check of `assets/src`.
- `assets/test/tsconfig.json` — the options of the type check of the tests. It extends
  `assets/tsconfig.json` and adds the types of Node.
- `.oxlintrc.json` — the rules of the lint.
- `.c8rc.json` — the files and the limits of the coverage.
- `package.json` — the tools, with a pinned version of each.
- `Mix.Tasks.Compile.Presenter` in `mix.exs` — the compiler that makes the bundle, with the esbuild version and profile.

`mix compile` makes `priv/static/presenter.js` with esbuild, in front of the Elixir
compiler. The first `mix compile` downloads the esbuild binary from the npm registry, and
the download passes the proxy of the remote container. Git does not hold the bundle. A
source newer than the bundle makes a new bundle and a new compile of `Expresso.Renderer`.
A project that takes Expresso from GitHub makes the bundle in the same way when it compiles
the dependency. The compiler gives esbuild its version and profile, because a dependency
does not load `config/config.exs`.

The compiler is the module `Mix.Tasks.Compile.Presenter`. It is in `mix.exs` and not in
`lib/`, because Mix runs the compilers before it compiles `lib/`. It runs esbuild in each of
these conditions:

- A source is newer than the bundle.
- The bundle is not present.
- The command has `--force`.

esbuild reads `assets/src/main.ts` and each file that it imports, and `Expresso.Renderer`
reads the bundle at compile time. `mix clean` removes the bundle. The download of the
esbuild binary needs the applications `inets` and `ssl`. The compiler starts them before it
runs esbuild, as `mix esbuild` does.

The commands are:

```sh
npm install            # the hook runs this command in a remote session
npm run check          # tsc, the type check
npm run lint           # oxlint with the type-aware rules
npm run format:check   # prettier --check, which changes no file
npm run format         # prettier --write, which formats each file
npm test               # node --test under c8, which also measures the coverage
npm run audit          # npm audit, the advisories of the packages in package-lock.json
```

`mix check` runs each of these commands except `npm run format`. `npm run audit` reads only
`package-lock.json` and needs the network. It covers the development dependencies too,
such as Pele and Temml, which Node runs when a deck renders, and Playwright.
`dependencies.md` tells how to act on an advisory.

`npm test` gives each test 30 seconds. A test that does not end in that time fails, and
the output gives the name of the test. The option `--test-force-exit` then ends the run,
also when a timer of the test stays active. Without the two options, a promise that never
settles stops `npm test` and `mix check` with no time limit.

`npm test` runs only the files whose names match `assets/test/**/*.test.ts`. A file with
tests and a different name does not run, and `tsc` and `oxlint` accept it. Therefore
`assets/test/files.test.ts` fails when a file of `assets/test` imports `node:test` and its
name does not end in `.test.ts`. A helper file of the tests, such as `nth.ts`, must not
import `node:test`.

`fast-check` gives the property tests. It is a development dependency, and the bundle does
not import it. [Property tests](unit-tests.md#property-tests) tells how `stream_data` does the same for the Elixir
code. Each property of the presenter script gets `RUNS`, which is 500, as
`config/config.exs` gives each property of `stream_data`. Thus a property gets the same
number of runs in the two languages.

Three files hold the properties of the presenter script:

- `assets/test/state_property.test.ts` generates times, stamps, the positions of clicks and
  the distances of swipes.
- `assets/test/speaker_property.test.ts` generates the times of the speaker view and the
  values of its address parameters.
- `assets/test/interpreter_property.test.ts` generates a sequence of 0 to 60 keys, clicks,
  swipes, fragments and messages on each fixture deck.

An array of events gets `size: "max"`, because `fast-check` makes approximately 10 items or
fewer without it. `test/expresso/presenter/interpreter_property_test.exs` holds the same
properties and more for the Elixir interpreter. The TypeScript interpreter also gets fixed
events from the [fixtures of the interpreter](#fixtures-of-the-interpreter). For each event,
it must return the result of the Elixir interpreter.

When a property fails, `fast-check` gives a `seed` and a `path`. Give both to `fc.assert`
as parameters to get the same value again.

Node runs the test files with no build step. Node 24 reads a `.ts` file
directly when the file uses only erasable syntax, and `erasableSyntaxOnly` in
`tsconfig.json` makes the compiler refuse other syntax.

`package.json` gives `"type": "module"`. Thus Node reads each `.ts` file as an ES module
at once. Without the field, Node parses each file two times and writes a
`MODULE_TYPELESS_PACKAGE_JSON` warning for it. `assets/test/module_type.test.ts` makes
sure that Node writes no such warning. `priv/pele`, `priv/temml` and Playwright have their
own `package.json`, so the field does not change them.

`assets/tsconfig.json` has more options than the plan of `docs/typescript.md` gives.
`isolatedModules` and `verbatimModuleSyntax` refuse syntax that esbuild cannot compile one
file at a time. These options refuse code that is unused, unreachable or incomplete:

- `noImplicitReturns`
- `noFallthroughCasesInSwitch`
- `noUnusedLocals`
- `noUnusedParameters`
- `allowUnreachableCode: false`
- `allowUnusedLabels: false`

`noUncheckedIndexedAccess` gives each index access the type `T | undefined`. A test uses
`nth` of `assets/test/nth.ts`, which stops the test for a missing item.
`exactOptionalPropertyTypes` refuses `undefined` for an optional property. The options do
not change the bundle.

`assets/tsconfig.json` gives `"types": []`, so `assets/src` has no types of Node. The bundle
runs in the browser, which has no `process`, `Buffer`, `require` or `setImmediate`. esbuild
bundles these names with no change and no warning, and the browser then throws a
`ReferenceError`. With no types of Node, `tsc` refuses these names in `assets/src`.

The tests run in Node, so `assets/test/tsconfig.json` adds `"types": ["node"]`.
`npm run check` runs `tsc` on each of the two files. `npm run lint` gives oxlint no
`--tsconfig`, so oxlint uses the `tsconfig.json` nearest to each file.

## Lint and format of the script

Four tools check the presenter script, and each has one job:

| Tool | Command | Its job |
| --- | --- | --- |
| `tsc` of TypeScript 7 | `npm run check` | The types, and the options of `assets/tsconfig.json` and `assets/test/tsconfig.json`. |
| `oxlint` with `oxlint-tsgolint` | `npm run lint` | Defects that the types allow, such as a promise that nothing handles. |
| Prettier | `npm run format:check` | The layout of `assets/`. `.prettierignore` names the files of a generator. |
| `c8` | `npm test` | The coverage floor: the lowest part of `assets/src` that the tests of `assets/test` must run. |

`.oxlintrc.json` turns on the category `correctness` and the plugin `import`. A list of
plugins replaces the default list, so the file also names `typescript`, `unicorn` and
`oxc`. These rules apply to `assets/src` and to `assets/test`:

- `typescript/no-floating-promises` — each promise is awaited, ends with `.catch`, or has
  `void`. A call of `test` or `describe` of `node:test` returns a promise that Node
  handles, so the rule allows it.
- `typescript/no-misused-promises` — a promise does not go where a value or a function
  with no promise goes, such as the condition of an `if`.
- `typescript/await-thenable` — `await` gets a promise.
- `typescript/only-throw-error` and `typescript/prefer-promise-reject-errors` — the code
  throws an `Error`, and a promise rejects with an `Error`.
- `typescript/switch-exhaustiveness-check` — a `switch` on a union has a `case` for each
  member, or a `default` branch. The option `considerDefaultExhaustiveForUnions` accepts
  the `default` branch.
- `import/no-cycle` — no module imports itself through other modules.

These rules apply to `assets/src` only:

- `typescript/no-unsafe-argument`, `no-unsafe-assignment`, `no-unsafe-call`,
  `no-unsafe-member-access` and `no-unsafe-return` — the code does not use a value of type
  `any` with no guard. Examples are `MessageEvent.data`, `window.opener` and the result of
  `JSON.parse`.
- `no-restricted-imports` — the bundle imports only the modules of `assets/src`, and no
  npm package.

The modules of the state are `state.ts`, `interpreter.ts`, `deck.ts`, `program.ts`,
`decode.ts`, `speaker.ts`, `advance.ts` and `rehearse.ts`. They do not touch the document,
so two more rules apply to them:

- `no-restricted-imports` — they do not import `dom.ts` or `main.ts`.
- `no-restricted-globals` — they do not read `document`, `window`, `location`, `history`,
  `navigator`, `localStorage` or `sessionStorage`.

When you add a module of the state, add it to the `files` list of this override.

To fix a finding of `no-floating-promises`, give the promise a `.catch` that handles the
error. A promise whose error is not important gets `void`, with a comment that tells why.
`main.ts` writes an error of the layout check to the console, as the check writes each
problem.

A message from the other window, `window.opener`, and `JSON.parse` of the storage or of
the address have the type `any`. The script must examine such a value before it reads a
field. The handler of the messages takes a `MessageEvent<unknown>`, so `tsc` also refuses a
read of `event.data` with no type guard, such as `isRequest` of `state.ts`.

`deck.ts`, `program.ts`, `chart.ts`, `embed.ts`, `media.ts` and the line of `window.opener`
in `main.ts` trust a value. They read the JSON text that the renderer writes, or the window
that opened the speaker view.
Each gives its value a type with an explicit `as` assertion. Give a new trusted value an
assertion in the same way. Give a value from a different source a decoder or a type guard.

These are the reasons for the choice of the tools:

- **oxlint, and not ESLint.** The rules that need the types come from `tsgolint`, which
  is built on TypeScript 7.0.2, the version of `package.json`. `typescript-eslint` does not
  support TypeScript 7, because TypeScript 7.0 has no programmatic API. The version of
  `oxlint-tsgolint` follows the version of TypeScript, and `package.json` gives the two
  versions. Change the two versions together.
- **Few rules.** The category `suspicious` reported each type assertion of the document,
  such as the result of `querySelector`, and `strict` with the other options of
  `tsconfig.json` already refuses most of the defects of the other categories. A rule
  that reports correct code teaches you to ignore the lint. Add a rule when it finds a
  real defect in this code.
- **Prettier, and not oxfmt.** oxfmt, the formatter of the same project as oxlint, is
  approximately 30 times faster. On 2026-10-10 it was at version 0.72, and with a width of
  80 it changed the layout of 3 files. Prettier takes approximately one second for
  `assets/`. Look at oxfmt again after its version 1.0.

## Size of the bundle

The renderer puts `priv/static/presenter.js` inline in each deck. Thus each byte of the
bundle is a byte of each deck. The test `test/expresso/presenter_bundle_size_test.exs`
fails when the raw bundle is larger than 64 KiB (65,536 bytes). The raw bundle is the file
that esbuild writes, before any compression.

The bundle was approximately 56 KB on 2026-12-16. The budget leaves room for planned
growth, and it catches a large growth that nobody planned.

To raise the budget, a pull request that crosses it does these steps:

1. Change `@budget` in the test.
2. Give the reason for the growth in the description of the pull request.

Do not raise the budget to make the test pass with no reason. First look for a smaller
way to write the new code.

## Coverage of the script

`npm test` runs `node --test` under `c8`, which measures the coverage of `assets/src` from
V8. `.c8rc.json` gives these global limits:

| Measure | Limit | Value on 2026-12-03 |
| --- | --- | --- |
| Lines | 88% | 88.5% |
| Branches | 92% | 92.61% |
| Functions | 86% | 87.1% |

`npm test` fails when the coverage is less than a limit. The option `all` also counts a
module that no test imports, at 0%. When the pattern of the test files finds no file, each
module counts at 0%, and `npm test` fails. `node --test` alone passes with `tests 0`.

The text report shows the coverage of each module after the tests. The temporary files go in
`node_modules/.cache/c8`, and `.gitignore` ignores that directory.

Raise a limit after new tests make the coverage larger. Keep each limit a little below the
value, because a small change to the code can change the value. Do not lower a limit to make
`npm test` pass. Add a test for the new code.

`move.ts`, `background.ts` and `layout.ts` have a low coverage, approximately 47% to 60%. They
need the real layout of a browser, and the browser tests of `test/e2e` cover them. For this
reason, `.c8rc.json` gives global limits, and no limit for each file.

`c8`, and not the coverage of Node, measures the coverage. `node --test
--experimental-test-coverage` showed three defects in Node 24:

- The merge of the coverage of the test processes counted some lines that no test runs.
- Two identical runs gave different values.
- A module that no test imports did not show, and a pattern that found no file passed.

The line count of `c8` counts a comment line as covered. Thus the line value is a little
larger than the real value. This is acceptable for a floor.

## Mutation testing

Coverage tells which lines a test runs. It does not tell if a test checks the result of a
line. Mutation testing finds such a gap. [StrykerJS](https://stryker-mutator.io) changes
the code in small ways, for example `<` to `<=`, and it runs the tests for each change. A
change is a mutant. A test that fails kills the mutant. A mutant that survives shows code
that no test checks.

The run is a manual trial. It is not a step of `mix check` or of the workflow, because
some surviving mutants are noise, and a gate on the score would fail for them.

Run it from the root of the repository:

```sh
npm run mutate
```

`stryker.config.json` gives the settings:

- `mutate` lists the core modules: `state.ts`, `interpreter.ts`, `speaker.ts` and
  `decode.ts`. A run for more modules takes much longer.
- The runner is `tap`. It runs each file of `assets/test/` as a script of Node, and it
  reads the TAP report of the file. Thus `nodeArgs` gives `--test-reporter=tap`. Node
  prints a different report to a pipe by default, and each mutant then ends with an error.
- `coverageAnalysis` is `perTest`. A mutant runs only the test files that run its line.
- `ignorePatterns` keeps `_build/`, `deps/` and other large directories out of the copy
  of the project that StrykerJS makes. Without it, the copy fails on a socket in
  `_build/`.

On 2026-12-16, a run took approximately 2.5 to 3 minutes on a machine with 9 cores. It
copies the project to `.stryker-tmp/`. The text report and the JSON report
`reports/mutation/mutation.json` show the result. `.gitignore` ignores both directories.

To read the result, look at each mutant with the status `Survived` or `NoCoverage`. The
report shows the line, the change and the test files that ran the line. For each one,
decide:

- A real gap: the changed code has an effect that a user can see. Add a test that fails
  for the mutant.
- Noise: the change has no effect that a test can see. Examples are a change of the text
  of an error that only `validate.ts` reads, `Number("")` that is `0` where a guard
  refuses `0`, and a branch that the trusted program of the renderer never reaches.

Do not add a test for noise. About 1 survivor in 5 shows a real gap. The score also changes
a little between runs, because a mutant that makes a test wait forever counts as killed
after a time-out.

Run it after a change to one of the four modules, and add a module to `mutate` when it
holds logic that the tests must check. Look at it again for permanent use only if the manual
runs keep finding real gaps.

## Schema of the presenter

`Expresso.Presenter.Schema` describes the JSON form of each value that Elixir writes for
the script: the program, the list of the steps, the commands of an element, and the
message between the two windows. It is the one source of these forms:

- `Expresso.Presenter.Verifier` reads the fields of the state, the built-in functions and
  the kind of each value from it.
- `Expresso.Test.SchemaWriter` writes `assets/src/schema.ts`. That file holds a
  TypeScript type, a decoder, and for a form of strings a constant, for each form. After
  the forms, it holds each constant of `Expresso.Presenter.Schema.constants/0`, such as
  `ELEMENT_KINDS`. The modules of the script import their types from it, and `tsc` makes
  sure that each decoder agrees with its type.
- A record form, such as `written_entry`, names the value at each place of an array.
  `Expresso.Presenter.Schema.Record.write/2` writes the array in that order, and the
  converter of `schema.ts`, such as `fromWrittenEntry`, reads it in the same order. The
  tests of the script write an array with the converter back, such as `toWrittenEntry`.
- `Expresso.Presenter.Schema.Check` examines a decoded JSON value with the same forms. The
  verifier uses it for the values of a definition. The property tests of
  `test/expresso/presenter/schema_test.exs` make random decks, and they make sure that
  each program and each list of the steps agrees with its form.

The test `assets/src/schema.ts agrees with the forms of the schema` fails when the file
does not agree with the schema. After a change to a form or to a constant, such as a new
row of `Expresso.Element.kinds/0`, do these steps:

1. Write the file again:

   ```sh
   EXPRESSO_SCHEMA=write mix test test/expresso/presenter/schema_test.exs
   ```

2. Run `npm run check` and `npm test`.
3. Commit `assets/src/schema.ts` with the change.

The script trusts the program and the list, so the bundle does not decode them. The bundle
decodes only the message from the other window, because another page or an extension of
the browser can send any value. `decodeMessage` ignores a key of `fields` that it does not
know, because a window of a later version of Expresso can send a new field of `sync`. For
this reason, `fields` has the form `{:open_partial, fields}`. Each call in `schema.ts` has
the annotation `@__PURE__`, so esbuild removes each decoder that the script does not use.
Prettier does not format the file, and `.prettierignore` names it.

## Fixtures of the interpreter

The TypeScript interpreter must return the result of the Elixir interpreter for each
event. Node cannot run Elixir, so Git holds the results of the Elixir interpreter in
`assets/test/fixtures/presenter.json`. `interpreter.test.ts` runs the same events, and it
compares each result. The tests of `main.ts` also read the programs and the lists of keys
from this file.

`Expresso.Test.PresenterFixtures` makes the file. Its test in
`test/expresso/presenter/fixtures_test.exs` fails when the file does not agree with the
text that `json/0` returns. After a change to `Expresso.Presenter.Default` or to an
interpreter, do these steps:

1. Write the file again:

   ```sh
   EXPRESSO_FIXTURES=write mix test test/expresso/presenter/fixtures_test.exs
   ```

2. Run `npm test`.
3. Commit the file with the change.

Prettier does not format the file, because `.prettierignore` holds its directory. The file
has one line for each deck and for each case, so a diff shows each changed case.

The key of a deck gives the steps of each slide. A count `3` means the steps 1 to 3, and a
count `0-3` means the steps 0 to 3, so a slide with a step 0. The key `"1,0-3,2"` is a deck
of three slides, and its second slide has a step 0.

A call of a DSL has no parentheses. Expresso has two DSLs: the deck DSL of
`Expresso.Extension` and the presenter DSL of `Expresso.Presenter.Extension`.
`.formatter.exs` holds the list `spark_locals_without_parens`, and `mix format` then adds
no parentheses. After a change to an entity or an option of a DSL, run this command to make
the list again:

```sh
mix spark.formatter --extensions Expresso.Extension,Expresso.Presenter.Extension
```

The task needs the `sourceror` package, which is a development dependency. The formatter
removes no parentheses, so write a new call without them.

`test/expresso/formatter_test.exs` compares the list with the two extensions. It fails when
an option or an entity has no entry, and its message gives the command.

Sobelow gives a warning for `Phoenix.HTML.raw/1`. When the input is safe, put a
`# sobelow_skip` comment above the function, with the reason in a comment above it.
`Expresso.Renderer.render/1` and `Expresso.Element.Diagram.render/1` show this pattern.

Prettier formats the files in `assets/`. `package.json` pins the version, and
`npm install` gives the command. Run `npm run format`, which is not one of the checks.

## Fixture of the number formats

`format` and `formatStat` in `assets/src/chart.ts` write the number of a count at each
frame. They copy `Expresso.Element.Chart.Plot.label/1` and
`Expresso.Element.Stat.format/3`, so Git holds numbers and their texts from Elixir in
`assets/test/fixtures/numbers.json`. `assets/test/chart.test.ts` compares the two functions
with the file.

`Expresso.Test.NumberFixtures` makes the file, and `test/expresso/number_fixtures_test.exs`
fails when the file does not agree with it. After a change to a format in Elixir, do these
steps:

1. Write the file again:

   ```sh
   EXPRESSO_FIXTURES=write mix test test/expresso/number_fixtures_test.exs
   ```

2. Run `npm test`, and change the function of the script until the test passes.
3. Commit the file with the change.

## Tables of keys

`docs/reference/presenter.md` holds a table of keys for each mode, and `Expresso.Test.KeyTables` makes each
table from `Expresso.Presenter.Default`. Its test in
`test/expresso/presenter/key_tables_test.exs` fails when a table does not agree with the
module. After a change to a binding, write the tables again, and commit the page with the
change:

```sh
EXPRESSO_KEYS=write mix test test/expresso/presenter/key_tables_test.exs
```

Do not change the text between `<!-- keys present -->` and `<!-- /keys -->` by hand. Put
a rule that a table does not give in the text after the table.
