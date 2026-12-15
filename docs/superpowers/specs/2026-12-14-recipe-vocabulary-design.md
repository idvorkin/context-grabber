# One recipe vocabulary across Igor's apps (context-grabber's part)

Bead `context-grabber-56um`, story 1985. Igor, 2026-12-14 (Inbox 2222.5): "one shared recipe vocabulary across the
apps (same just recipe names for build, test, deploy, ipad, etc.). Write it down once (e.g. in chop-conventions) and
align each app to it." The vocabulary is written once, in chop-conventions'
[ios-codev recipes.md](https://github.com/idvorkin/chop-conventions/blob/main/skills/ios-codev/recipes.md).

## Summary

The same job has the same `just` name in every app, so a person or an agent who knows one app's recipes can build,
test and install any other without reading its justfile. Context Grabber had the most names of its own (the
`native-` ones); it takes the shared names for the jobs the vocabulary covers.

## Goals

- `just fmt`, `just lint`, `just test-full`, `just test-sim` and `just device [phone|ipad|<udid>]` work here and do
  what the vocabulary says.
- Nothing a recipe does changes: only its name.
- Every old name keeps working for one release (until at least 2027-01-14) and says what it was renamed to.

## Non-goals

- Renaming the recipes the vocabulary doesn't cover (the build steps, the lint steps on their own, the board and
  simulator tools).
- Changing what the gate runs.

## What the user sees

| Job | New name | Was |
|---|---|---|
| format the Swift in place | `just fmt` | `just native-format` |
| every lint, changing nothing | `just lint` | `just native-lint-format` then `just native-lint` (both still there) |
| every lint and every host test, no selection | `just test-full` | `just native-test` |
| the simulator smoke | `just test-sim` | `just native-test-sim` |
| build, install and launch this checkout on one device | `just device` (the phone), `just device ipad`, `just device <udid>` | `just native-run-device`, with `DEVICE=<udid>` for another device |

- `just device` with no argument installs on the phone, or on the device `DEVICE` names, as before. `just device
  ipad` installs on the iPad whose id is in the iPad's local id file; with no such file it stops and says how to
  name it. Any other argument is a device id. The install is recorded in the deploys ledger as a cable install, as
  before.
- An old name prints one line, "just <old>: renamed to just <new>", to the error stream, then runs the new recipe
  with the same arguments. It does not appear in `just --list`.
- `just build` and `just run` are unchanged (the simulator build and the Mac app).
- The ladder, the walk, and every message that names a recipe name the new one. The walk still reads a story whose
  Status line names an old recipe as that recipe's check.
- The gate's own config is read from the default branch, so its commands keep working under either name; only its
  prose moves to the new names here.

## Acceptance criteria

- Each new name runs exactly what its old name ran (same steps, same locks, same deploys record).
- Each old name still runs, prints its rename line once, and exits with the new recipe's status.
- No script or recipe in the repo calls an old name, so a normal run prints no rename line.
- AGENTS.md lists the recipes under the shared names and links the vocabulary.
