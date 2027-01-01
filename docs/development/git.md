# Branches, commits and pull requests

This page tells you how to send a change to Expresso: the branch, the pull request, a stack
of pull requests and the commit message.

## Branches and pull requests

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

`.github/workflows/check.yml` runs the checks for a pull request, in parallel jobs. Do not
wait for that result. Run `mix check` before each commit, as [The checks](checks.md) tells.
The Nix shell gives the same versions as the workflow, so a check on your machine gives the
same result. Tell the maintainer in the pull request which commands you ran.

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

The commits before this convention do not obey this specification. Do not change those
commits.
