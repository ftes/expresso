# Contributing

This document tells you how to make a change to Expresso and send it as a pull request.

## Make a change

1. Get the toolchain. [The toolchain](docs/development/toolchain.md) gives the versions and
   how to get them, with Nix or without it.
2. Read [Branches, commits and pull requests](docs/development/git.md). It gives the
   conventions for a branch, a pull request and a commit message. "Prose style" below tells
   how to write English text.
3. Make a branch. Do not commit to `main`.
4. For a change to the DSL, change [`usage-rules.md`](usage-rules.md) too. That file gives
   an AI agent the rules of Expresso in the project of a user.
5. Run `mix check` before each commit. [The checks](docs/development/checks.md) tells what
   each check needs.
6. Push the branch, and open a pull request. In the pull request, tell the maintainer which
   checks you ran.

The maintainer merges the pull request. A change that needs more than one pull request goes
as a stack, and [Branches, commits and pull requests](docs/development/git.md) tells how
to open one.

## Prose style

Write all English text in Simplified Technical English (ASD-STE100, Issue 9), and write no
mannered prose. Apply this style to:

- Commit messages.
- Pull request titles and descriptions.
- Code comments, and `@doc` and `@moduledoc` text.
- Markdown files, such as the guides, the reference pages and the design documents.

Do not apply this style to code, to identifiers, or to text that you quote from a tool, a
log or a third party.

Mannered prose puts a metaphor or a flourish where a direct statement can go. The reader
must then find the meaning of the phrase. Say what you mean, and use the literal phrase.
For example, write "this check finds real defects". Do not write "this check earns its
keep".

[Prose style](docs/development/prose-style.md) gives each rule, with examples. You can get
the ASD-STE100 specification at no cost from https://www.asd-ste100.org.

## Documents for a contributor

[`docs/development.md`](docs/development.md) lists a page for each topic, such as the
browser tests, the workflow and the presenter script. These documents give the design and
its reasons:

- [`docs/architecture.md`](docs/architecture.md) — how the code makes an HTML document from
  a deck.
- [`docs/overlays.md`](docs/overlays.md) — the design for overlays, which are the steps
  inside one slide.
- [`docs/typescript.md`](docs/typescript.md) — the plan for the presenter script in
  TypeScript, and its result.
- [`docs/dim-state.md`](docs/dim-state.md) — the design for a dim state with a color for
  each role.
- [`docs/tree.md`](docs/tree.md) — the design for the element `tree`, and its result.

The site at https://rellen.github.io/expresso/ shows only the documents for a user. GitHub
shows each document of this list.
