# Repository Guidelines

## Build

- `cmake -S . -B build-check -DCMAKE_BUILD_TYPE=RelWithDebInfo && cmake --build build-check`:
  compile-only check; installs nothing.
- `./own-build`: clean RelWithDebInfo build in `build/`, then `sudo cmake --install`
  into `/usr/local`. It needs sudo, so the user runs it themselves.
- `./freeze-bt.sh`: manual capture tool for UI freezes (backtraces + frame-sync state).

## Commit Guidelines

Upstream commits use plain imperative subjects. Local patch commits use
`type(scope): description`, e.g. `fix(multitab): prevent Mutter frame sync stalls`.
Keep subjects under 50 characters and wrap bodies at 72. Explain the change,
the reasoning and how it was verified.

## Local Branch Workflow

These rules cover the local patch stack, not upstream policy.

- Local `master` is `origin/master` plus the local commits.
- `origin` is upstream; never push to it. `fork` is the public fork
  `ptkgh/roxterm`, whose `patches` branch is a copy of local `master`.
- Push only when asked: `git push --force-with-lease fork master:patches`.
  Updates rebase the stack, so the push has to be forced.
- Pushed commits are public and effectively permanent. Commit with the
  GitHub no-reply address and check for personal data before pushing.
- Send a fix upstream from its own branch cut from `origin/master`.
- Make each change on a `<type>/<topic>-YYYYMMDD` branch cut from `master`,
  then fast-forward `master` to that branch.
- Keep each code commit independently droppable. Put rationale and
  verification in commit messages, not in a separate notes file.
- Update with `git pull --rebase=merges`. Afterwards, use
  `git cherry -v origin/master master` to find local fixes that upstream has
  merged, and drop them. Recheck the osc52/multitab threading and GTK lifecycle
  code even when the patches apply cleanly.
- `own-build` and `freeze-bt.sh` are local commits; keep them POSIX-compatible.
- Leave alone the untracked `build-*/` trees, the `freeze-*.txt` captures, and
  the `.resume-*` files, which `.git/info/exclude` ignores.
