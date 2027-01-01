# Dependency test

This page tells you how the dependency test uses Expresso outside this repository.

The test of `test/dependency/` makes a Mix project in `_build/dependency_project`.
The project takes Expresso as a dev dependency from the path of the repository, as
`docs/how-to/render-a-deck-in-your-project.md` tells a user to do from GitHub. The test
runs `mix deps.get`, then `mix expresso` on a deck of the project with the `root` option.

```sh
mix test --only dependency
```

`mix test` excludes this test, because it needs the network for the dependencies of the
project. The test uses the code of the working tree, so it finds a change that breaks
Expresso as a dependency before a merge.

The project is in `_build/dependency_project`, and the test keeps it. The project gets
`mix.lock` of Expresso, so its dependencies have the same versions. The first run compiles
each dependency and takes approximately 200 seconds. A later run compiles only the files
that changed, and takes approximately 10 seconds. A change to an element struct compiles
`lib/expresso/extension.ex` again, and that takes approximately 10 seconds. The job
`dependency` of the workflow has its own cache, which keeps the project. To start from a
new project, remove the directory:

```sh
rm -rf _build/dependency_project
```
