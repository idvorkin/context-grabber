# Server-driven pieces (option A): build plan in slices

**Spec:** [2026-11-30-server-driven-native-design.md](../specs/2026-11-30-server-driven-native-design.md). Igor picked
option A, *described pieces*, on 2026-11-30 at 08:55 (Cockpit ask igor2-88g.1928, relayed by Larry). **Issue:** #1564.

Each slice is one context-grabber PR plus one Cockpit change that Larry builds, the same split as #1564. The app half
always tolerates absence: a field it doesn't get, or doesn't understand, leaves the old look. The two halves can land
in either order. Before building, the field names of each slice are posted on Larry's thread and agreed there.

## What is already proven

- **The page chip** (#1567, stories 1705 and 1706): an optional `chip {label, icon?, tint?}` and an optional
  `link {url, label?}` on each thread, from `GET /chat` (the summary too) and `GET /chat/<key>`. The app decodes them
  in `ChatThreadChip.swift`, draws the chip in `ChatViews.swift`, and puts *Open …* and *Copy link* in the long press.
- **The machine chip** (Cockpit main 06e30b3): the same `chip` field with `tint: "purple"` and `laptopcomputer` or
  `server.rack` as its icon. It needed no app change, which shows the pattern works.

## Slice 1: one piece mechanism, and actions on a thread

**What Igor sees.** A thread row can carry more than one chip, for example *Page* and the machine, instead of one. Long
pressing a row offers the actions the Cockpit names for that thread. Examples are *Open PR #1567*, *Archive* and
*Unarchive*; Archive is the done gesture, so there is no separate *Mark done*. Each appears beside the row's own actions, which stay. The Cockpit can add a new action to the
menu without an app release.

**Wire.** On each thread, all fields optional:
- `chips: [chip]`, up to 3 drawn, in order. The single `chip` stays accepted, so a Cockpit that sends only `chip` still
  works; when both come, `chips` wins.
- `actions: [{id, label, kind, url?, icon?, destructive?}]`. `kind` is one of `open` (a web URL), `copy` (copies `url`)
  or `post` (`POST /chat/<key>/action` with `{id, seen?}`; it can wait offline). A `kind` the app doesn't know is
  skipped. The ids are the Cockpit's (its story 362): `open_pr`, `archive`, `unarchive`.
- `last_id` on each row, the newest message's id: a `post` sends it as `seen`, so an Archive queued offline that
  lands after a newer reply is answered `changed: false, reason: "newer message"` instead of burying the reply.
- The app sends `X-Grabber-Pieces: chips,actions;build=<sha>` on its chat reads, so the Cockpit knows which kinds this
  build draws. The Cockpit may use the header to keep sending only `chip` to older builds.

**Cockpit half (Larry).**
- Emit `chips` and `actions` on `GET /chat` (summary too) and `/chat/<key>`.
- Accept `POST /chat/<key>/action {id, seen?}`. It must be idempotent per action id, because the app may resend after
  being offline. Its answers, and what the app does with each:
  - 200 `{changed: true}`: done; the next list read shows it.
  - 200 `{changed: false}`: a stale post (Archive on an archived thread); quiet.
  - 200 `{changed: false, reason: "newer message"}`: the thread stays; its row says *Not archived: a newer message
    came*, as a note, not an error.
  - 400 (a missing id or a bad thread key), 404 (an id the Cockpit doesn't know) and 409 `{reason}` (one that doesn't
    apply): a copyable error carrying the reason, the thread, the action and what it saw; never sent again.
  - No answer or a 5xx: the Cockpit is away or down; the pass stops and that action and the rest wait.
  - Any other status (401, 403, 408, 429, …): that action waits and the pass goes on to the next.
- The actions: *Open PR* on threads that link one (`open_pr`, `open`), *Archive* on a live thread and *Unarchive* in
  its place on an archived one (`post`).

**App half.**
- Decode `chips` and `actions` next to the existing chip (`ChatThreadChip.swift`; `ChatThreadAction` is new).
- Draw up to three chips. The long-press menu lists the described actions after the built-in ones.
- A `post` action goes through the chat outbox that messages already use: it shows *Not sent yet* until the Cockpit
  takes it, and it is sent once per id.
- Send the header from the chat client.

**Verified.**
- Host tests decode each field, and skip unknown kinds, malformed entries and more than three chips.
- A preview shows a row with two chips and the menu.
- The launch hook runs against the fake Cockpit with a `post` action, offline and then online, and its log shows the
  action queued once and then sent once.
- Against the live Cockpit, the app's decoder is run over `GET /chat` (the check #1567 used).

**Offline.** Chips and actions come from the last thread list the app saved, so they still show offline. *Open* needs
the network and says so. *Copy* works offline. A `post` action queues.

## Slice 2: the big widget's card

**What Igor sees.** The large widget's card has a title, up to three lines and up to four buttons, as the Cockpit
describes them. *Start a chat* (#1563) and the others become entries the Cockpit can reorder or replace without a
release. The built-in card stays as the fallback.

**Wire.**
- `GET /widget/card` returns `{title, lines: [string], buttons: [{id, label, icon?, kind, url?}], as_of}`.
- `kind` is `open-app` (a `grabbernative://` link the app already handles, such as `chat?new=1`), `open` (a web URL) or
  `intent` (one of the app's existing intents, named).

**Cockpit half (Larry).** Serve the card. Today's four buttons are its first content.

**App half.**
- The widget's timeline provider reads the card and saves it in the shared container, with its time.
- It draws the described card, and falls back to the built-in one when it has none.
- Buttons map to `widgetURL` or `Link` only. Never put `invalidatableContent()` on a `Button(intent:)` label (AGENTS.md).

**Verified.**
- Host tests cover the decoding and the fallback.
- The widget UI test checks the described buttons, and that *Start a chat* opens the new chat.
- A phone screenshot, because widgets exist only on the phone.

**Offline.** The widget draws the last card it saved, with *as of <time>* when that is more than an hour old.

## Slice 3: Inbox sections

**What Igor sees.** Besides the decision cards, the Inbox shows sections the Cockpit describes, such as *Builds to
install* and *PRs waiting on you*. Each item has a title, a line and the slice 1 actions.

**Wire.** `GET /inbox/sections` returns `[{id, title, items: [{id, title, line?, chips?, actions?}]}]`.

**Cockpit half.** Serve the sections from the asks, `/builds` and the PR source it already reads.

**App half.** One generic section view that reuses slice 1's chips and actions. Decision cards keep their own view.

**Verified.** The host decoder, a preview, and the launch hook against the fake Cockpit.

**Offline.** The last sections are drawn with *as of <time>*, and `post` actions queue.

## Slice 4: the row's second line and badges (optional)

**What Igor sees.** A thread row's second line, for example *PR merged · on the phone*, and a count badge.

**Wire.** `subtitle` and `badge {count?, label?}` on each thread.

**Cockpit half, app half and verification** follow slice 1's pattern, all on the thread list.

**Offline.** The same as slice 1.

## Settled: how long a queued action waits

Until it is sent, with no expiry (Larry, 2026-11-30). The Cockpit treats a stale `post` as a no-op that answers ok, so
a late send changes nothing, and nothing is left for Igor to decide. Slice 1 is built this way (stories 1707–1709).
