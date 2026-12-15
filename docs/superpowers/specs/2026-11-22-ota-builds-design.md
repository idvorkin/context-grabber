# Development builds over the air: `just ota` and the build after each merge batch

Bead `context-grabber-omes`. Igor, 2026-11-22 (via Larry): he is staying on development builds, and wants the build
loop written down and made faster. Until now a development build reached the iPad over the cable or the network
(`just native-run-device`, BugKit's `deploy-all.sh`), or through a script in an agent's scratch folder that copied a
development-signed package to the Cockpit's `/builds` page, from where the iPad installs it over the air.

## Goals

- One command on the Mac builds main as a development-signed package the iPad can install over the air, and puts it
  on the Cockpit's `/builds` page.
- It says what it built: the version, the build number, the commit and the package's checksum, and how long each
  step took.
- It refuses to publish a package the iPad could not install: one whose profile does not list the iPad.
- A watcher builds main by itself after each batch of merges. It speaks on the Cockpit thread only when something
  needs a person (Larry, 2026-12-14: every success post woke him); a published build is in its publish log. It runs as a service on the Mac (Igor, 2026-12-14), so main reaches /builds minutes after a merge
  without anyone starting it.
- One document explains every way a build reaches a device, signing and its renewal, adding a device, and what
  would make the loop faster.

## Non-goals

- Replacing the cable or network install, or TestFlight. They stay as they are.
- Debug builds over the air. The package stays a Release archive until Igor decides (open question in the
  2026-12-14 build-deploy study).
- Building branches: what `just ota` builds is always main. (A build installed on a device, from whatever commit, is
  also copied to the page as it is: see "Every install lands on /builds".)
- Making the loop faster in this change. The document lists the options with their estimated savings; each is its own
  change.

## `just ota`

- Switches the Mac's checkout to main and brings it up to date, then archives it as `just testflight --archive-only`
  does (the same build stamps, the same build number, the same signing lock and screen-lock guard), and exports the
  archive signed for development, for the devices in the team's profile. It never makes the App Store export, so an
  App Store Connect key with the Developer role is enough to publish.
- Checks that every embedded profile can be read and lists the iPad. The id comes from the local file git ignores
  and is never printed whole. A failed check stops publication and explains what needs attention.
- Publishes the package to the Cockpit's builds folder as `grabber-<commit>.ipa` after the transfer completes. A
  failed transfer leaves any existing build available. The host and folder can be named in the environment.
- Ends with one line naming the version, the build number, the commit, the first characters of the package's SHA-256
  and where it went, and a line with each step's seconds (also kept in a local timing log).
- Says when each profile expires.
- `--dry-run` says what it would build and where it would go, and checks that the iPad's id is known, without
  switching branches, building, signing or copying.
- Only one runs at a time on the Mac: a second one, by hand or from the watcher, stops at once and says another is
  running.
- Checks that the Cockpit answers before it archives. Every call to the Cockpit has a time limit. When Tailscale SSH
  waits for an approval, it stops at once, before the archive, prints the login link and ends with its own exit code.
- A copy that fails or runs past its limit is tried again with the same package, up to three times, never a second
  archive.
- A Mac that stays locked, a lost Xcode account and a missing iPad end it with distinct exit codes, so the watcher can
  tell "try again later" from "a person must act".

## `just ota-watch`

- Runs as a service: installed once from the main checkout, it starts at login, comes back if it stops, and carries
  on after the Mac sleeps. It can also run in the foreground; only one watcher runs at a time.
- Polls main on GitHub every 30 seconds, and each poll runs the newest watcher on main.
- A batch is one or more merges into main followed by two minutes with no further merge. When a batch ends, the
  watcher publishes main in a build lane, at a lower priority than the lanes' own work, so it never slows a merge.
  The publish builds main as it is when it starts: a merge that landed while it waited for a lane is in it.
  A published build posts nothing to the thread: its version, build, commit and pull requests go to the watcher's
  own log and publish log. Only a failure is posted (below).
- It remembers the last commit it built in a file outside the repository, so a restart neither rebuilds nor skips a
  batch. A build posted by hand counts as published. On its first run, with neither, it starts from main as it is and
  builds nothing until the next batch.
- The batch is judged on when the merges happened, not when the watcher saw them, so a watcher started after a batch
  builds it on its first poll. The Mac is kept awake while a batch is open.
- A publish that could not start because the Mac was locked or every build lane was busy is tried again at the next
  poll. No failure stops the watcher:
  - a failure is written up in its problems log (the reason, the commit, the publish's own lines and where its full
    output is) and told to the lead on the thread once per commit and reason;
  - a Tailscale approval is retried every two minutes; the watcher also opens its login link in the Mac's browser,
    once per link, so the approval is one click on the Mac; a person-must-act failure or an unreachable Cockpit every
    ten;
  - any other failure three times, ten minutes apart, then not until main moves.
- Each publish is one line in its publish log: the commit, version, build and PRs, when its oldest and newest merges
  landed, when it started and finished, and the seconds from each to published. Its status shows whether the service
  runs, the last publishes and any open problem.
- Another app runs its own watcher with the same service, naming its checkout, its publish command and its thread.

## Every install lands on /builds

Igor, 2026-11-25: "Why new builds not uploaded" — the page had one build from the morning while newer ones had gone
straight to his devices. He wants the page never behind the devices, for every app.

- Every install on a device, the network install to every device and the cable install to one, also puts the very
  build it installed on the page as `grabber-<commit>.ipa`. Nothing is built or signed a second time.
- It happens in the background after the install. The install and the launch don't wait for it, and a copy that
  fails never fails the install; the outcome is one line in a local log.
- When the page already has that commit's build, nothing is copied: the file is touched, so it shows as the newest.
- A build from uncommitted changes goes up as `grabber-<commit>-dirty.ipa`, never under the clean commit's name.
- The installed build is the Debug build the devices run; `just ota`'s is Release. Both are development-signed.

## Every install signs with the App Store Connect key

Igor, 2026-12-14: "just use the OTA path and be done". The Mac keeps losing Xcode's Apple ID, through locked-screen
builds and because it stopped saving app preferences on 12-02. Only `ota` and `testflight` signed with the key, so
every cable or network install stopped on a missing account.

- When the App Store Connect key is set up (the same three values `ota` and `testflight` use), the cable install
  (`just native-run-device`) and the network install (`just deploy`) sign with it too. They build incrementally, as
  before, with no archive, and they never need Xcode's Apple ID.
- The key's ids and path are never printed.
- Without a usable key from this checkout, the recipe adds no key, and BugKit's signing guard may still add the Mac-wide key from its own config; the plan line says so. With neither key nothing changes: the build signs with Xcode's Apple ID and waits for an unlock, as before.
- A build that needs what the key's role can't do (registering a new device with a Developer key) still needs the
  account. The error says so.

## The deploy document

One document covers: the cable and network install to named devices and what *unavailable* means; waiting for a
device to come back before deploying; the over-the-air build and the watcher; signing (automatic signing, the one
signing build at a time, the screen-lock guard, a locked Mac); renewing the development profile (it expires after a
year); adding a device; the development and production iCloud environments; and what would make the loop faster,
each with an estimated saving.

## Acceptance criteria

- `just ota` on a clean main produces a development-signed package whose profile lists the iPad, copies it to the
  Cockpit's builds folder named by its commit, and prints the version, build, commit and checksum.
- With no iPad id, or a profile without the iPad, nothing is copied and the reason is printed; the full id never is.
- `just ota --dry-run` builds and changes nothing and prints the plan.
- Two ota runs at once: the second stops at once.
- With merges on main two minutes old and none newer, the watcher builds and logs the build's version, build, commit
  and the merged pull requests' titles, posting nothing to the thread; with a merge newer than that, it waits; with nothing new, it does nothing.
- A watcher restarted between batches neither rebuilds the last build nor misses the next batch; a build posted by
  hand is not rebuilt.
- Installed as a service, the watcher is running after a login, a sleep or its own exit.
- A failed build, an unreachable Cockpit or a pending Tailscale approval never stops the watcher; the lead is told
  once, with the login link for an approval (which also opens in the Mac's browser once per link), and the publish log names every publish's merge-to-published seconds.
- The deploy document is linked from the agent instructions and the testing guide.
- After `just deploy` or `just native-run-device` installs a commit, the page lists `grabber-<that commit>.ipa` within
  the copy's time, the install having finished without waiting for it; a second install of that commit copies
  nothing; with the Cockpit unreachable, the install still succeeds and the log says the copy failed.
- With the key set up and Xcode's account list empty, `just deploy --only ipad` builds, installs and launches on the
  iPad, and `just native-run-device` passes the key to its build; neither prints the key's values.
