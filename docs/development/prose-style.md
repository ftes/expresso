# Prose style

This page gives the rules for English text in Expresso. They apply to each commit message,
pull request, comment and document.

Write English prose in Simplified Technical English (ASD-STE100, Issue 9), and write no
mannered prose. "Mannered prose" below tells what it is.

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

## Words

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

## Verbs

- Use the active voice in an instruction.
- Use the passive voice in descriptive text only when the actor is unknown or is not important.
- Use only these verb forms: the infinitive, the imperative, the simple present, the simple past, the simple future, and the past participle as an adjective.
- Do not use the present perfect. Write `we removed the dependency`. Do not write `we have removed the dependency`.
- Use an `-ing` form only as a technical noun, or as a modifier in a technical name.

## Sentences

- Write no more than 20 words in an instruction.
- Write no more than 25 words in a descriptive sentence.
- Give one instruction in one sentence.
- Keep all the necessary words. Do not remove an article, a subject or a verb to make a sentence short.

## Paragraphs

- Write no more than six sentences in a paragraph.
- Write about one topic in one paragraph.
- Use a vertical list when the material is complex.

## Mannered prose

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

## Formatting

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
