# TypeScript for the presenter script

This document gave a plan for the presenter script in TypeScript. The code contains the
plan, and "Progress" gives the date of each step. The document ends with five decisions.

## Constraint

One constraint holds. The output of Expresso is one HTML file that stands alone. The file
holds the presenter script, and a person can open the file with no other file. A minified
script is acceptable.

Nothing else holds. The structure of the script today, and the form of the `script`
element today, are results of a small first version. They are not constraints. The plan
below changes both.

## Script before the conversion

Until 2026-09-13, `assets/main.js` was the presenter. It held the number of the current
slide, and it read the keys `j`, `k` and `p`. It showed a slide with the inline
`style.display` property. It had approximately 35 lines in one file, with no `import` and
no `export`.

`Expresso.Renderer` read the file with `File.read!/1` at compile time, and it wrote the
text into one `script` element. The file was an `@external_resource` of the renderer. No
build step existed, and no test existed. A person ran a Playwright recipe by hand.

## Why now

`docs/overlays.md` gives the largest change that the script will get. The script must hold
a step index for each slide, read `data-max-step`, write `data-step`, and possibly apply
class names. That work makes the script three or four times larger, and it adds state that
a person can get wrong.

A conversion of 35 lines costs little. A conversion after the overlay work costs more, and
the overlay code then goes into the script without types and without tests. Therefore do
the conversion first.

## Design

### Source

Put the source in `assets/src/`, as a set of modules:

- `state.ts` — the state of the presenter and the function that changes it. The state is
  the number of the slide and the number of the step. The function takes a state, a key
  and the limits of the deck, and it returns a new state. It does not touch the document.
- `dom.ts` — the code that reads the document and writes to it. It reads the limits from
  the `section` elements, and it applies a state with `style.display` and, later, with
  `data-step`.
- `main.ts` — the entry. It reads the initial state, it adds the `keydown` listener, and
  it connects `state.ts` to `dom.ts`.

This split gives the state a unit test, and it keeps the document code thin. The overlay
code then goes into `state.ts` with a test for each rule of `docs/overlays.md`.

Use only the syntax that Node can erase. Do not use `enum`, `namespace` or a parameter
property. The option `erasableSyntaxOnly` in `tsconfig.json` makes the compiler refuse the
other syntax. Node runs a `.ts` file with such syntax directly, and the tests below need
this.

### Bundle

esbuild makes one script from the modules. It reads `main.ts`, it follows each `import`,
it strips the types, and it writes one file in the IIFE format with `--minify`. The
target is `ES2020`. The floor of the browsers is a date, and not a browser version:
`docs/overlays.md` puts it at July 2024. Chrome 126, Safari 17.5 and Firefox 128 are the
browsers of that date. Each of these browsers runs ES2020, so `ES2020` is a conservative
target. The script can call an API that each engine gave before July 2024, such as
`replaceChildren`, with no guard.

The IIFE format gives a classic script with no module statement. Therefore the `script`
element of the renderer keeps its form, and the script runs at the same point in the
document as the script today. See the third decision for the alternative.

esbuild comes from the Hex package `esbuild`. The package downloads one binary, and Elixir
runs it. Therefore `mix compile` needs no Node. The package needs `runtime: false` and no
`only:` option, because the compile of a release also makes the bundle.

The bundle goes to `priv/static/presenter.js`. Git does not hold this file, so add it to
`.gitignore`. A minified file gives a diff that no person can read, and a build that is a
part of `mix compile` needs no copy in Git.

### Compile step

Add a Mix compiler, `Mix.Tasks.Compile.Presenter`, in `mix.exs`, and put it in front of
the Elixir compiler:

```elixir
compilers: [:presenter] ++ Mix.compilers()
```

The compiler runs esbuild when a file under `assets/src/` is newer than the bundle. The
order makes sure that the bundle exists before the Elixir compiler reads it.

### Renderer

`Expresso.Renderer` reads `priv/static/presenter.js` with `File.read!/1` at compile time,
as it reads `assets/main.js` today. Each file under `assets/src/` becomes an
`@external_resource` of the renderer, so a change to a source file starts a new compile of
the renderer. A `Path.wildcard/1` at compile time gives the list.

The `script` element does not change. The renderer writes the bundle with
`Phoenix.HTML.raw/1`, as it does today. Do not put the text `</script>` into a string in
the source. That text closes the element early. esbuild does not escape it.

### Type check

esbuild strips the types, and it does not check them. `tsc --noEmit` checks them. Add
`assets/tsconfig.json`:

```json
{
  "compilerOptions": {
    "target": "ES2020",
    "lib": ["ES2020", "DOM"],
    "module": "esnext",
    "moduleResolution": "bundler",
    "allowImportingTsExtensions": true,
    "noEmit": true,
    "strict": true,
    "erasableSyntaxOnly": true,
    "types": ["node"]
  },
  "include": ["src", "test"]
}
```

Node needs the extension in an import, such as `import { next } from "./state.ts"`.
esbuild accepts this form. `tsc` accepts it with `allowImportingTsExtensions`, which needs
`noEmit`. The option `types` gives the test files the types of `node:test`.

### Tests

Node runs a `.ts` file directly, and it has a test runner. Put the tests in
`assets/test/`, and run them with `node --test assets/test/`. No other tool is necessary.

This works on Node 24, which `.tool-versions` gives. It also worked on Node 22.22, which
the remote container gave at that time. A test of two cases ran on this container with no
flag and with no build step.

The tests cover `state.ts`. The Playwright recipe in `docs/development/browser-tests.md` covers `dom.ts`
and `main.ts`. Add one line to that recipe: make sure that `document.compatMode` is
`CSS1Compat`, so that the result comes from the standards mode.

### Tools

Add `package.json` at the root of the repository, with `typescript`, `@types/node` and
`prettier` as development dependencies, and with these scripts:

- `check` — `tsc -p assets`.
- `test` — `node --test "assets/test/**/*.test.ts"`. A directory as the argument does
  not work, and Node reports the directory as one failed test.
- `format` — `prettier --write assets`.

Pin each version, and commit `package-lock.json`. Add `node_modules/` to `.gitignore`.
esbuild is not in `package.json`, because the Hex package gives it.

Each environment gets Node from its own source, and the tools from `package.json`:

- The Nix shell gives Node 24. Run `npm install` in the shell. Remove `prettier` from
  `shell.nix`, so that one file gives the version.
- The remote container gets Node from `.claude/hooks/session-start.sh`, which also runs
  `npm install`. The container has a global `tsc` from the image of the harness. Do not
  use it. It is not a part of this repository.

`mix compile` needs Node in no environment. The type check and the tests need Node, and a
person runs them before a commit.

### Documents

- `CLAUDE.md` — add `npm run check` and `npm test` to the commands in "Build and test".
- `docs/development.md` — add a section for the script: the source, the bundle, the
  check, the tests and the `compatMode` line in the Playwright recipe.
- `docs/architecture.md` — in "Presenter", name `assets/src/` as the source and
  `priv/static/presenter.js` as the bundle. In "Render pipeline", add the compiler.
- `docs/overlays.md` — in "JavaScript code", name `state.ts` for the rules and
  `dom.ts` for the attributes.

## Progress

Each step is done, on 2026-09-13. `assets/main.js` is not in the repository. Two facts
came from the work, and the plan above did not give them:

- The compiler `Mix.Tasks.Compile.Presenter` is in `mix.exs`, and not in `lib/`. Mix runs
  the compilers before it compiles `lib/`, so a compiler in `lib/` is not present when Mix
  needs it. Mix loads `mix.exs` first.
- Elixir compares the content of an `@external_resource`, and not its time. A `touch` of a
  source does not start a compile of the renderer. A content change does.

On 2026-09-13, the bundle of the presenter was 662 bytes. Chromium reports `CSS1Compat`, and the
keys `j`, `k` and `p` give the same result as the script before the conversion.

## Steps

Do the steps in this order. Each step leaves the repository in a state that compiles and
passes the checks.

1. Add the Hex package `esbuild` and its configuration. Run `mix esbuild.install`. Make
   sure that the download passes the proxy of the remote container. The hook downloads
   from the npm registry today, so the registry is reachable.
2. Add `package.json`, `assets/tsconfig.json` and the `.gitignore` lines. Run
   `npm install`. Commit the lockfile.
3. Write `state.ts` with the state of today: the slide number, and the keys `j` and `k`.
   Write its tests. Run `npm test`.
4. Write `dom.ts` and `main.ts`. Move the code of `main.js` into them. Remove `main.js`
   with `git rm`.
5. Add the Mix compiler and the `compilers` line. Run `mix compile`. Read the bundle.
   Make sure that it has no `import`, no `export` and no `</script>`.
6. Point the renderer at the bundle and at the sources. Run `mix compile` again. Make sure
   that a change to `state.ts` starts a new compile of the renderer.
7. Run the Playwright recipe. Make sure that `j`, `k` and `p` give the same result as
   before, and that `document.compatMode` is `CSS1Compat`.
8. Add `npm install` to the hook, and run the hook by hand. Remove `prettier` from
   `shell.nix`.
9. Update the four documents.
10. Run each command in "Build and test" of `CLAUDE.md`, `npm run check` and `npm test`.
    Commit.

## Decisions

The maintainer accepted proposals 1 to 4 on 2026-09-13, and proposal 5 later. The decisions
are settled.
A later change needs a new decision, and this document then records it.

### 1. Where does the bundle step run?

There are two options:

1. **A Mix compiler with the Hex package `esbuild`.** `mix compile` makes the bundle, and
   it needs no Node. Git does not hold the bundle. This is the design above.
2. **An npm script, with the bundle in Git.** `npm run build` makes the bundle, and a
   person commits it. `mix compile` reads the file as today. A check compares the file
   with a new build.

The decision is option 1. A minified file in Git gives a diff that no person can read. A
stale file in Git is a defect that the check finds only when a person runs the check.
Option 1 gives one source of truth, and it costs one Hex package.

### 2. Does the renderer read the bundle at compile time or at run time?

At compile time, the renderer holds the bundle in a module attribute, as it does today.
At run time, the renderer reads `priv/static/presenter.js` with
`Application.app_dir/2` on each render.

The decision is compile time. It is the smallest change to the renderer. The binary that
Burrito makes then holds the script in the code, and not in a file. The run-time
option lets a person change the script without a new compile, and nobody needs that.

### 3. Does the script element get `type="module"`?

An inline module script runs after the document is complete, and it has its own scope.
The IIFE bundle has no module statement, so it runs in a classic `script` element as the
script does today.

The decision is the classic element. The behavior at run time is then equal to the
behavior today, and the conversion changes one thing at a time. Change the element when
a reason appears.

### 4. Is the order of the work correct?

The decision is to do this conversion before the overlay code. At the time of the
decision, this conversion was item 2 of "Open work" in `docs/architecture.md`, and the
overlay code was item 3.

### 5. Does the bundle take a runtime dependency from npm?

The maintainer asked if the script can use fp-ts or Effect. The proposal is no. The
reasons are:

- `mix compile` runs esbuild, and it needs no Node. A runtime import from `node_modules`
  stops this. The job `lint` of `.github/workflows/check.yml` runs `mix compile` with no
  `npm ci`.
- The renderer writes the bundle into each deck, and each deck is one HTML file. Thus each
  byte of the bundle goes into each deck.
- `state.ts` was already a functional core at that time. Its `next` was a pure function,
  and each change made a new object. Today `run` in `interpreter.ts` is that function. An invalid input gives the same state.
- fp-ts gets only maintenance, because its author went to Effect. Effect 4 is a release
  candidate (`4.0.0-rc.117`), and the `latest` tag of Effect is `3.22.2`.

A trial bundled a small sample of each library with the flags of the esbuild profile of
`Mix.Tasks.Compile.Presenter`. The gzipped size comes from `gzip -9n`. These are the sizes, in
bytes:

| Sample                                       | Minified | Gzipped |
| -------------------------------------------- | -------- | ------- |
| The presenter bundle at commit `d14ca3f`     | 12,924   | 4,445   |
| fp-ts 2.16.11: `Option`, `Either` and `pipe` | 3,992    | 1,406   |
| neverthrow 8.2.0: `Result`                   | 7,009    | 2,200   |
| effect 3.22.2: `Option` and `Either`         | 9,672    | 3,656   |
| effect 3.22.2: `Micro.runFork`               | 18,553   | 6,952   |
| effect 4.0.0-rc.117: `Effect.runFork`        | 25,819   | 9,306   |
| effect 3.22.2: `Effect.runFork`              | 142,420  | 47,222  |

The libraries give two useful things: the properties of the functional style, and strict
types. The project gets both at no cost to the bundle:

- `fast-check` is a development dependency, and it tests the properties of `state.ts`,
  `speaker.ts` and `interpreter.ts`.
- `assets/tsconfig.json` has more strict options, and the types of `state.ts` are
  readonly.
- The switches of the actions are exhaustive, so a new action is an error of the type
  check.

With `strict`, the types `T | undefined` and `T | null` do the work of an `Option`,
because the compiler makes each caller handle the missing value. A `Result` is useful when
a function must tell its caller why it failed. A survey of `assets/src/` at the time of
the decision found no such function. Some of these names are no longer in the code:

- `fromHash`, `follow`, `choose`, `move`, `go`, `position` and `select` give the same state
  for an invalid input.
- `binding`, `swipe` and `durationAttribute` give `undefined`, and `transition`,
  `upcoming`, `talkLength` and `thumbnail` give `null`. No caller needs a reason.
- `limits` in `dom.ts` reads `data-max-step` with `Number(...) || 1`. The renderer writes
  this attribute.
- `slide` in `dom.ts` throws an error for a missing slide. A missing slide is a defect of
  the renderer, so the error is correct.
- `fullscreen` in `main.ts` ignores a refusal of the browser. The key has no other effect.

When a function needs a `Result`, add a small local type in `assets/src/result.ts`, and no
dependency.

The decision is no runtime dependency from npm. The merge of the pull request that adds
this decision accepts the proposal. After that change, the bundle is 13,268 bytes
minified and 4,554 bytes gzipped.

The same reasons apply to a library of decoders, such as Zod. The script decodes the
message from the other window with `assets/src/decode.ts`, a module of approximately 180
lines with no dependency. `Expresso.Presenter.Schema` describes each value, and a test
writes `assets/src/schema.ts`, which holds the type and the decoder of each value. The
bundle holds only the decoder of the message. On 2026-10-01, this change made the bundle
go from 8,979 to 9,846 bytes minified, and from 3,702 to 4,054 bytes gzipped.

## Lint

On 2026-10-10, `npm run lint` added oxlint with the type-aware rules of `tsgolint`, and
`mix check` began to run the four `npm` commands. The first run found one promise that
nothing handled: the layout check in `main.ts`. Issue #688 added the rules for a value of
type `any`. Issue #705 added the rules for import cycles and for the imports and globals in
the modules of the state. "Lint and format of the script" in
`docs/development/presenter-script.md` gives the rules and the reasons.
