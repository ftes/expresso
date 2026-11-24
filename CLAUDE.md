# CLAUDE.md

This file gives guidance to Claude Code when it works in this repository.

## Orientation

Expresso makes one HTML document from a deck. A browser then presents the deck.

Read these documents before you change the code:

- `docs/architecture.md` — the two input paths, the render pipeline, the templates, the
  elements, the DSL, the presenter and the build. Its section "Open work" gives the next
  items in the order of their value. It has no item at this time.
- `usage-rules.md` — the rules of Expresso for an AI agent that writes a deck in the
  project of a user: the shape of a deck, the elements, the steps and the commands. The
  package `usage_rules` copies it into that project. Change it with each change to the
  DSL. No test compiles its examples, so render each example that you change.
- `docs/overlays.md` — the design for overlays, which are the steps inside one slide. The
  code contains each part of the design. The document ends with six decisions, and
  each is settled.
- `docs/development.md` — how to get a toolchain, how to run the checks and how to look at
  a deck in a browser. Each topic has a page in `docs/development/`, and the index lists
  them.
- `docs/typescript.md` — the plan for the presenter script in TypeScript, and the record
  of its result. The code contains this conversion.
- `docs/tree.md` — the design for the element `tree`, which shows a hierarchy as boxes and
  lines, such as an org chart or the use of a disk. The code contains this design. The
  document records nine decisions, and each is settled. Its last section, "Result",
  tells what changed during the work.
- `docs/dim-state.md` — the design for a dim state with a color for each role. The code
  contains this design. The document records five decisions, and each is settled. Its
  last section, "Result", tells what changed during the work.
- `docs/hidden-slides.md` — the design for a slide that the talk skips, such as a backup
  slide. The code contains this design. The document records twelve decisions, and each is
  settled. Its last section, "Result", tells what changed during the work.
- `docs/inline-steps.md` — the design for a part of a text that shows or changes at its
  own steps, such as one word of a sentence. The code contains this design. The document
  records ten decisions, and each is settled. Its last section, "Result", tells what
  changed during the work.
- `docs/slide-backgrounds.md` — the design for the background of a slide: an image, a color
  or a gradient behind its content. The code contains this design. The document records ten
  decisions, and each is settled. Its last section, "Result", tells what changed during
  the work.
- `docs/typewriter-effect.md` — the design for the effect `:type`, which shows the text of
  an element one character at a time. The code contains this design. The document records
  ten decisions, and each is settled. Its last section, "Result", tells what changed
  during the work.
- `docs/speaker-notes.md` — the design for the notes of the speaker: Markdown in a note,
  and a note for some steps of a slide. The code contains this design. The document records
  ten decisions, and each is settled. Its last section, "Result", tells what changed
  during the work.
- `docs/accessibility-preferences.md` — an investigation of a deck in forced colors, with
  the preference for more contrast, and against three new criteria of WCAG 2.2. It records
  the state on 2026-11-15 and a proposal for each defect. The maintainer answered its two
  questions, and the code contains each proposal. Its section "Result" tells what
  changed. Issues #603 and #604 hold the parts that nobody measured. Its last section,
  "Native theme and the audio controls", records a measurement of 2026-11-27.
- `docs/export.md` — the design for the export from the command line: a PDF of a deck, and
  a PNG file of each slide, from a headless Chrome or Chromium. The code contains this
  design. The document records ten decisions, and each is settled. Its last section,
  "Result", tells what changed during the work.
- `docs/laser-pointer.md` — the design for the laser pointer of the presenter: a red dot
  that goes with the mouse, in the two windows. The code contains this design. The
  document records ten decisions, and each is settled. Its last section, "Result",
  tells what changed during the work.
- `docs/drawing.md` — the design for the drawing of the presenter: lines that the
  presenter draws on a slide during the talk, with a pen or with a highlighter. The code
  contains this design. The document records ten decisions, and each is settled. Its last
  section, "Result", tells what changed during the work.
- `docs/zoom.md` — the design for the zoom of the presenter: a part of a slide that fills
  the window during the talk. The code contains this design. The document records ten
  decisions, and each is settled. Its last section, "Result", tells what changed
  during the work.
- `docs/timed-advance.md` — the design for a deck that goes to the next step after a time:
  the `advance` option, the `loop` option and the clock of the steps. The code contains
  this design. The document records ten decisions, and each is settled. Its last section,
  "Result", tells what changed during the work.
- `docs/rehearsal.md` — the design for the rehearsal: the speaker view records the time
  of each slide, and it gives the lines of the `advance` option. The code contains this
  design. The document records ten decisions, and each is settled. Its last section,
  "Result", tells what changed during the work.
- `docs/external-media.md` — the design for an `image`, a `video` and an `audio` element
  that keep their file next to the document, in place of a data URI, and for the
  `external` option of the deck. The code contains this design. The document records ten
  decisions, and each is settled. Its section "Result" tells what changed during the
  work, and what a later change added.
- `docs/document-tags.md` — the design for the `meta` and `link` elements of the
  document: the description, the author, the generator, the color scheme, the theme
  color, the address of the deck, the tags of a link preview, the icon and `robots`. The
  code contains these tags. The document records a decision for each of 13 tags.
- `docs/small-windows.md` — the design for a slide in a window that is smaller than 1280
  by 720 pixels, such as the screen of a phone, and for the viewport tag. It also gives
  the design of the deck option `scale :fit`, which lets the text grow in a larger window.
  The code contains this design. The document records 22 decisions, and each is settled. Its sections
  "Result", "Result for a phone" and "Result for a large window" tell what changed during
  the work. Nobody tested a deck on a real phone.
- `docs/graph-diagrams.md` — the design for a `diagram` from the source of a graph, in the
  language of Graphviz or of D2. The code contains this design. The document records ten
  decisions, and each is settled. Its last section, "Result", tells what changed during
  the work.
- `docs/mermaid-diagrams.md` — the design for a `diagram` from the source of Mermaid, drawn by
  Pele in Node. The code contains this design. The document records ten decisions, and each
  is settled. Its last section, "Result", tells what changed during the work.
- `docs/scatter-plots.md` — the design for the chart kinds `:scatter` and `:bubble`, which
  show each item as one mark with a position, a symbol, a color and a size. The code contains
  this design. The document records ten decisions, and each is settled. Its last section,
  "Result", tells what changed during the work.
- `docs/waterfall-charts.md` — the design for the chart kind `:waterfall`, which shows how a
  start value changes through increases, decreases and totals. The code contains this design.
  The document records ten decisions, and each is settled. Its last section, "Result",
  tells what changed during the work.
- `docs/math-parts.md` — the design for a `math` element that takes LaTeX and gives a name to
  each part of a formula, so a step can color, dim or move one part. The code contains this
  design. The document records ten decisions, and each is settled. Its last section,
  "Result", tells what changed during the work.
- `docs/part-copies.md` — the design for a copy of a part of a diagram or of a formula, which
  moves to a different place while the part stays. The code contains this design. The
  document records ten decisions, and each is settled. Its last section, "Result", tells
  what changed during the work.
- `docs/line-links.md` — the design for a link from a sub-term of a line of a derivation to
  the sub-term of an earlier line that it comes from. The code contains this design. The
  document records ten decisions, and each is settled. Its last section, "Result", tells
  what changed during the work.
- `docs/each-occurrence.md` — the design for a part that names each occurrence of a symbol
  in a formula, and for each token with a text in a code element. The code contains this
  design. The document records ten decisions, and each is settled. Its last section,
  "Result", tells what changed during the work.
- `docs/line-rewrites.md` — the design for a `rewrite` entity, which makes the next line of a
  derivation from a line before it by a substitution or by a rule. The code contains this
  design. The document records ten decisions, and each is settled. Its last section,
  "Result", tells what changed during the work.
- `docs/beta-reductions.md` — the design for a `reduce` entity, which makes the next line of
  a derivation by one β-reduction and shows it in four steps. The code contains this design.
  The document records ten decisions, and each is settled. Its last section, "Result",
  tells what changed during the work.
- `docs/reveal-first-step.md` — the design for a slide that opens with no child of `reveal`
  on it: the slide gets a step 0 in front of step 1, and the option `reveal_with_slide`
  gives the earlier steps back. Issue #716 asked for it. The code contains this design. The
  document records twelve decisions, and each is settled. Its last section, "Result", tells
  what changed during the work.
- `docs/demo-themes.md` — the design for the pictures of the guides in Rosé Pine: a light
  file with Dawn and a dark file with Moon, which a `picture` element chooses. It also gives
  the size of the headings of each deck, with no capital letters. The code contains this
  design. The document records ten decisions, and each is settled. Its last section,
  "Result", tells what changed during the work.

## Build and test

A remote session has no Elixir. The hook `.claude/hooks/session-start.sh` installs a
toolchain at the start of the session. Run it by hand if a command reports that `mix` is
not present. `docs/development/toolchain.md` gives the details.

Run these commands before each commit:

```sh
mix compile --warnings-as-errors
mix format
mix credo
mix sobelow --exit --skip
mix hex.audit
mix usage_rules.sync --check
mix dialyzer
mix test
npm run check
npm run lint
npm run format:check
npm test
npm run audit
npm run check:vendor
mix test --only e2e
mix test --only graphviz --only d2 --only mermaid --only temml
mix test --only dependency
```

A commit that changes only Markdown files is an exception. Run these commands for it, and
not the others:

```sh
mix docs
mix test
mix usage_rules.sync --check
```

`mix test` is necessary, because some tests read the documents: they compile each code
block of a guide and of a reference page. Add
`mix test --only graphviz --only d2 --only mermaid --only temml` when the commit changes
`docs/reference/diagram-element.md` or `docs/reference/math-element.md`. Tell the
maintainer in the pull request that you ran these commands only.

Each command above passes at this time, and `mix check` passes as a whole. Keep them so. The
first four `npm` commands need Node and `npm install`, and the hook runs `npm install`.
`mix compile` does not need Node. It needs Zig, because Zigler compiles the GIF encoder of `tools/` in
dev and in test.

`mix check` runs each command above. It runs the formatter with `--check-formatted`.
`.check.exs` gives the tools.

A warning of the compiler makes each `mix test` command above fail: a warning in `lib/`,
`tools/`, `test/support/` or a test file. `mix.exs` gives this rule, so you do not add a
flag. Correct the cause of a warning. Do not stop the warning with a compiler option. A
warning that a test writes at run time does not make the run fail, so a test that expects
a warning must capture it. `docs/development/checks.md` gives the details in "Warnings in
`mix test`".

`mix usage_rules.sync --check` fails when the links at the end of this file are not
current. `mix usage_rules.sync --yes` writes them again, such as after a change to the
dependencies. `docs/development/dependencies.md` gives the details.

`mix test --only e2e` runs the browser tests of `test/e2e/`. They need Node, the Playwright
driver of `package.json` and Chromium. `mix test` excludes them. In a remote session, the
hook sets `EXPRESSO_CHROMIUM` to the Chromium of the container.
`docs/development/browser-tests.md` gives the details.

`mix test --only graphviz --only d2 --only mermaid --only temml` runs the tests that run a
tool that draws a graph or a formula. They need Graphviz, D2 and Node. The hook installs
Graphviz and D2. Node draws a Mermaid diagram with the copy of Pele in `priv/pele/`, and it
makes the MathML of a formula with the copy of Temml in `priv/temml/`. `mix test` excludes
them. `docs/development/graph-tools.md` gives the details.

`mix test --only dependency` runs the test of `test/dependency/`. It makes a project that
takes Expresso as a dev dependency, and it runs `mix expresso` there. It needs the network
for the dependencies of that project. `mix test` excludes it.
`docs/development/dependency-test.md` gives the details.

`mix hex.audit` fails for a dependency with a security advisory or a retirement on Hex.
`mix deps.get` writes a warning for the same advisory, and the session start hook runs it,
so read its output. `npm run audit` fails for an npm package of `package-lock.json` with a
security advisory, such as Pele, Temml or Playwright. The two audits need the network.
`docs/development/dependencies.md` tells how to act on an advisory.

These results come from Erlang/OTP 29.2, Elixir 1.20.5, Node 24.22.3 and Zig 0.16.0, which
`.tool-versions` gives. The hook installs these versions, the Nix shell gives them, and the
workflow uses them. Therefore a command in a session gives the same result as a command on
a machine.

Do not change a version in `.tool-versions` or in `mix.exs` to make a command work. Four
places give the toolchain, and `docs/development/toolchain.md` names each one. A change to one place
needs a change to the other three.

## Git

Do not commit to `main` and do not push to `main`. Make a branch, push the branch, and
open a pull request. The maintainer merges it.

When a change needs more than one pull request, open the pull requests as a stack:

1. Base the first pull request on `main`.
2. Base each next pull request on the branch of the pull request before it.
3. Link the pull requests as a native GitHub stack, in order from the bottom to the top:

   ```sh
   gh api -X POST 'repos/{owner}/{repo}/stacks' --input - <<'EOF'
   {"pull_requests": [101, 102, 103]}
   EOF
   ```

4. To add a pull request to an open stack, send the same body to
   `repos/{owner}/{repo}/stacks/<number>/add`.

The API refuses a stack when the base of a pull request is not the branch of the pull
request before it. `gh api` gets to this endpoint, so you do not need the `gh stack`
extension. The maintainer merges the stack from the bottom up.

`.github/workflows/check.yml` runs each command of "Build and test" for a pull request, in
parallel jobs. Do not wait for that result. Run the commands in "Build and test"
before each commit, because the session gives the same versions as the workflow. Tell the
maintainer in the pull request which commands you ran.

The jobs run on the versions of `.tool-versions`. The last job, `Erlang/OTP 29, Elixir 1.20,
Node 24`, needs each other job, and it fails when one of them fails. This job must pass.

## Commit messages

Use the Conventional Commits 1.0.0 specification. See https://www.conventionalcommits.org/en/v1.0.0/.

Write each commit message in this structure:

```
<type>[optional scope]: <description>

[optional body]

[optional footer(s)]
```

Use one of these types:

- `feat` — the change adds a feature.
- `fix` — the change corrects a defect.
- `docs` — the change affects documentation only.
- `style` — the change affects layout or format only. The behavior stays the same.
- `refactor` — the change alters structure. The behavior stays the same.
- `perf` — the change improves performance.
- `test` — the change adds or corrects a test.
- `build` — the change affects the build system, the dependencies or the toolchain.
- `ci` — the change affects the continuous integration configuration.
- `chore` — the change does not agree with the other types.

Obey these rules for the subject line:

- Put a colon and one space after the type.
- Add a scope only when the scope makes the change more clear.
- Put the scope in parentheses. Example: `fix(renderer): ...`.
- Start the description with a lowercase letter.
- Do not put a period at the end of the description.
- Write the description in the imperative mood. Write `add a slide template`. Do not write `added a slide template`.

Obey these rules for a breaking change:

- Put a `!` before the colon. Example: `feat(dsl)!: replace the deck macro`.
- Add a `BREAKING CHANGE:` footer. In the footer, tell the user what to do.

Put one blank line between the subject, the body and the footers.

The commits before this file do not obey this specification. Do not change those commits.

## Prose style

Write English prose in Simplified Technical English (ASD-STE100, Issue 9).

Apply this style to:

- Commit messages.
- Pull request titles and descriptions.
- Code comments.
- `@doc` and `@moduledoc` text.
- Markdown files.

Do not apply this style to:

- Code, identifiers and configuration values.
- Text that you quote from a tool, a log or a third party.

ASD-STE100 has two parts. Part 1 gives 53 writing rules. Part 2 gives a dictionary of
approximately 900 approved words. You can get the specification at no cost from
https://www.asd-ste100.org.

### Words

- Use one word for one meaning.
- Use the same word each time you refer to the same thing.
- Keep each word in one part of speech. The word `oil` is a noun. Write `Apply oil to the valve`. Do not write `Oil the valve`.
- Prefer the approved word. Write `make sure`. Do not write `verify`, `check`, `confirm` or `ensure`.
- Use American spelling.
- Do not put more than three nouns in a row.
- Do not use slang or jargon.

ASD-STE100 lets a project approve its own technical names and technical verbs. The
terms of Elixir, of the BEAM and of this build are approved technical words here. Examples
are `struct`, `macro`, `dependency`, `lockfile`, `compile` and `release`.

### Verbs

- Use the active voice in an instruction.
- Use the passive voice in descriptive text only when the actor is unknown or is not important.
- Use only these verb forms: the infinitive, the imperative, the simple present, the simple past, the simple future, and the past participle as an adjective.
- Do not use the present perfect. Write `we removed the dependency`. Do not write `we have removed the dependency`.
- Use an `-ing` form only as a technical noun, or as a modifier in a technical name.

### Sentences

- Write no more than 20 words in an instruction.
- Write no more than 25 words in a descriptive sentence.
- Give one instruction in one sentence.
- Keep all the necessary words. Do not remove an article, a subject or a verb to make a sentence short.

### Paragraphs

- Write no more than six sentences in a paragraph.
- Write about one topic in one paragraph.
- Use a vertical list when the material is complex.

### Mannered prose

Mannered prose puts a metaphor or a flourish where a direct statement can go. The reader
must then find the meaning of the phrase, and the metaphor can bring a meaning that the
writer did not intend.

Say what you mean. When a literal phrase is available, use it.

| Do not write | Write |
| --- | --- |
| a dial worth turning | a parameter to change |
| this check earns its keep | this check finds real defects |
| the watch mode sits on top of the renderer | the watch mode calls the renderer |
| `parse/1` gives a tuple | `parse/1` returns a tuple |
| the time of the change of the file | the time when the file changed |
| a person, the person who runs the command | you, the user, the presenter |

- Use `returns` for the result of a function. Use `gives` only for a thing that the user or
  a tool supplies, such as an option.
- Do not put an `of` phrase after an `of` phrase. Change the second phrase to a verb or to
  a possessive.
- Name the actor. Write `you` in an instruction, `the user` for a user of Expresso, and
  `the presenter` for the user who gives the presentation.

### Formatting

Write for two readers: a developer who uses Expresso to make a deck, and a developer who
works on the code of Expresso. Put the fact that the reader needs first.

- Start a `@moduledoc`, a `@doc` or a section with one sentence that tells its purpose.
- Use a numbered list for steps that occur in sequence.
- Use a bulleted list for three or more items that have no sequence.
- Use a table to compare items on the same attributes.
- Use a code block for a command or an example that the reader can copy.
- Put a file name, a command, an option and an identifier in backticks.
- Use a heading for each topic that a reader can look for.
- Use bold text only for a term at the point where you define it.

## Rules of the dependencies

The lines after this paragraph come from `mix usage_rules.sync`. Each one is a link to the
rules of a dependency for an AI agent. Read the rules of Spark before you change the DSL in
`lib/expresso/extension.ex`. Do not change these lines by hand.

<!-- usage-rules-start -->
<!-- ex_check-start -->
## ex_check usage
_ex_check_

[ex_check usage rules](deps/ex_check/usage-rules.md)
<!-- ex_check-end -->
<!-- mdex-start -->
## mdex usage
_Fast and extensible Markdown for Elixir_

[mdex usage rules](deps/mdex/usage-rules.md)
<!-- mdex-end -->
<!-- playwright-start -->
## playwright usage
_Elixir client for Playwright: a port of the official JavaScript client._

[playwright usage rules](deps/playwright/usage-rules.md)
<!-- playwright-end -->
<!-- shoddy-start -->
## shoddy usage
_Small functions for tasks that occur frequently in Elixir code._

[shoddy usage rules](deps/shoddy/usage-rules.md)
<!-- shoddy-end -->
<!-- sobelow-start -->
## sobelow usage
_Security-focused static analysis for Elixir & the Phoenix framework_

[sobelow usage rules](deps/sobelow/usage-rules.md)
<!-- sobelow-end -->
<!-- spark-start -->
## spark usage
_Generic tooling for building DSLs_

[spark usage rules](deps/spark/usage-rules.md)
<!-- spark-end -->
<!-- usage_rules-start -->
## usage_rules usage
_A config-driven dev tool for Elixir projects to manage AGENTS.md files and agent skills from dependencies_

[usage_rules usage rules](deps/usage_rules/usage-rules.md)
<!-- usage_rules-end -->
<!-- usage_rules:elixir-start -->
## usage_rules:elixir usage
[usage_rules:elixir usage rules](deps/usage_rules/usage-rules/elixir.md)
<!-- usage_rules:elixir-end -->
<!-- usage_rules:otp-start -->
## usage_rules:otp usage
[usage_rules:otp usage rules](deps/usage_rules/usage-rules/otp.md)
<!-- usage_rules:otp-end -->
<!-- usage-rules-end -->
