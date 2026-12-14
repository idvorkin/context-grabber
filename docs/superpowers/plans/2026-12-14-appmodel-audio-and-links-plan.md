# AppModel: the audio arbiter and the link runner as their own types

Bead `context-grabber-4gg7`, the 2026-12-14 review's fix #7 (finding A4), approved by Igor on 2026-12-14. A refactor
with no change in behaviour. Stories 1987, 1989, 1990 and 1991 (journey 11) track it.

## Why

`AppModel.init` wired about 40 closures in an order that matters. The audio floor's carrying-out (`askAudio`,
`requestMic`, `micHeld`, `isRecording`, the call's `willStart` and its live edge, the report's three mic hooks) and the
link effects runner (`apply`, `settled`, `screenGone`, `waitStarted`) were private methods of AppModel, so no test could
reach the order they run in. `mirror`, `dailyStrip` and `reporter` were implicitly unwrapped because `MirrorModel`
took the whole app and the reporter's hooks read it.

## What moves where

| Was (AppModel) | Now | Tested by |
|---|---|---|
| `askAudio`, `requestMic`, `micHeld`, `logMicRefusal`, `mic` | `AudioArbiter` (ContextCore/Audio), behind `Ports` | `AudioArbiterTests` |
| `call.willStart` body: ask `.callStarts`, then the call takes the mic | `AudioArbiter.callWillStart()`; locating stays in the app, after it | `AudioArbiterTests` |
| `callMicWatch` body: take or release the mic, then the gate | `AudioArbiter.callLive(_:)` | `AudioArbiterTests` |
| the report's `microphoneBusy`, `acquireMicrophone`, `releaseMicrophone` | `reportLook`, `reportTake`, `reportGiveBack` | `AudioArbiterTests` |
| `holdsAudio`, `isRecording`, the yields | `AppModel+Audio.swift`'s `audioPorts()` (the leaves only) | the phone |
| `apply`, `settled`, `screenGone`, `waitStarted` | `LinkRunner` (ContextCore/Links), behind `Ports` | `LinkRunnerTests` |
| `open(url:)`'s file / heart rate / link split and its `open_url` fields | `LinkIntake` (ContextCore/Links) | `LinkRunnerTests` |
| `mirror`, `dailyStrip`, `reporter` (`!`) | non-optional `lazy var`s, forced at the lines that set them before | the Mac build |
| `MirrorModel(app:)` | `MirrorModel(log:database:dailyPush:)` and a `refreshStrip` closure | the Mac build |

`screens` (the `HomeStack.State`) stays a `@Published` property of AppModel: views and the window names read it, and
the runner reaches it only through its ports. `present` and `closed` stay in AppModel: they are the openers.

## Order, pinned

- A call starting: the eulogy song yields to it, then the call asks for the microphone. If the call takes the floor,
  `mic_floor taken` is logged. Then chat's dictation yields, whether or not it held the floor. The report's dictation
  is stopped (`call_started`) only when the call took the floor from it. Only after that does the app ask for a
  location fix.
- A call going live: the mic is requested, then the gate closes for the timer and breathing. A call ending: the mic is
  released, then the gate opens. Both happen synchronously.
- An ask that a holder refuses stops at that refusal. Nobody yields, and `holdsAudio` is asked only as far as the
  first holder that says yes.
- A link: effects run in the stack's order. A wait records when it began, and its ceiling settles whatever is still
  pending. A screen that has gone settles sooner. The `links settled` line comes before the present it allows.

## Init order

`wireAudio()` is called where the four audio assignments were (after the strip is made, before `call.today`). The
mirror, reporter and strip are forced at their old lines in the old order, and `mirror.refreshStrip` is set right
after the strip is made. Nothing could refresh the strip before that point, since `dailyStrip?.refresh()` on a nil
strip was a no-op.
