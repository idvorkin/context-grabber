# Plan: Grabber's sends to the Cockpit (ffmo, vdhu)

Beads `context-grabber-ffmo` (adopt BugKit's CockpitClient) and `context-grabber-vdhu` (stream uploads, Idempotency-Key).
Read: Grabber `e295b316c`, bug-kit v0.3.23 (`94f5e9d`), cockpit `945726b`. By reading only; nothing was run or built.

## Recommendation

**Don't adopt CockpitClient's queue in Grabber. Fix the upload in Grabber's own sender, in two small PRs.**

Chat already reaches Larry once: each message has a permanent id, and the Cockpit checks it for a message and for a new
chat, with no time limit. The real gaps are the upload: it loads the whole file into memory, and a lost answer makes the
Cockpit store a second copy that no message uses.

| | A. Fix the upload here (recommended) | B. Extend CockpitClient, then move | C. Move to CockpitClient as it is |
|---|---|---|---|
| 100 MB file in memory | No | No, after bug-kit work | Worse: the queue keeps each body in one JSON file |
| Second copy after a lost answer | Fixed for 24 h | Fixed for 24 h | Fixed for 24 h |
| Message sent twice | Never, as today | Never, if the message id is kept | Never, if the message id is kept |
| One bad send | Others go on, as today | Needs new per-route rules | A 404 holds everything, forever |
| Chat's answer (which thread it landed on) | Kept | Needs a new API | Lost: the client throws the answer away |
| Items already waiting | Nothing to move | Risky move | Risky move |
| Size | 2 small PRs | bug-kit release, then about 4 PRs | about 4 PRs |

Sharing code is the only gain in B, and Exercise Analyzer already said no (`ea-aap`). Revisit B if the Cockpit needs a
per-device key on these routes: then share the key header and the Cockpit-origin rule, not the queue.

## Why the queue doesn't fit

CockpitClient has one ordered line, sends bytes and throws the answer away. Grabber's rules differ by route:

| Sender | Keeps its own rule because | Plan |
|---|---|---|
| Chat message, new chat | Needs the thread from the answer. 404 means the thread is gone (refused), not "later" | Stays |
| Inbox file or image upload | Needs the `ref` from the answer, then posts the message | Stays; PR 1 and PR 2 |
| Thread actions (Archive…) | 409 is a refusal with a reason; 401/429 hold one action, not all; `changed:false` is a note | Stays |
| Decisions (`/act`) | 409 is "already closed" or "changed", with a fresh copy. Never queued | Stays |
| Alert registration (`/push/register`) | The newest token matters; an old one must not go later | Stays |
| Board saves | 409 `batch_id_reused` is an error; the store has its own batch ids | Stays |
| Live context, daily summary, archive | Own ids and expiry; the server already drops repeats | Stays |
| Board asset PUT | The Cockpit's key layer covers POST only | Stays |

### 409 conflict, checked against the Cockpit

With an Idempotency-Key, a request still running answers 409. Without one, 409 already means refusal on thread actions,
decisions, archive, chat move and board saves. The two differ only in the error words. So **never add the key to those
routes** unless the Cockpit first marks the running case (for example, a header).

`/attachments` has no 409 of its own: every one is "still running". But Grabber treats any 4xx except 408 and 429 as
refused for good. **Adding the key without changing that would refuse a good file.** PR 2 changes both together.

### Replay, checked against the Cockpit

- Only a 2xx is kept, for 24 hours, by key, route and sender. A failure frees the key.
- A replayed upload answers with the first `ref`. If that stored file is gone, a retry with the same key would get the
  dead ref for a day. So *Send again* uses a new key.
- The streamed upload reads the body before it checks the key: a repeat saves a stored copy, not network.
- The Cockpit's own notes say a client counts 409 as delivered. The client says "wait". Grabber follows "wait"; Larry
  should fix the note.

## Spec changes (before code)

`2026-10-17-native-share-inbox-design.md`, Sending:
- A shared or picked file of any allowed size is sent without Grabber holding the whole file in memory.
- An upload whose answer was lost is not stored twice when retried within 24 hours. The message still lands once, however
  late.
- While the Cockpit says the same upload is still running, the item waits and tries again. It is not refused, and later
  items wait as they do for *too many at once*.
- *Send again* is a fresh upload.
- A file that vanished is refused with today's words; one deleted while uploading never posts its message.

New stories, IDs reserved when each PR starts: file memory (PR 1); lost upload answer, still running, Send again (PR 2).

## PRs

| PR | What | Main files |
|---|---|---|
| 1 | Upload a **file** from disk | `InboxSend`, `ChatSend` (request without a body), `InboxStore` (its URL and size), `InboxModel` (transport), tests |
| 2 | Upload key, 409 waits, Send again gets a new key | `ChatSend`, `InboxSend`, `InboxStore`, `InboxDelivery`, tests |
| 3, only if measured worth it | Stream **images** that need no conversion | `InboxSend`, `ChatSend`, tests |

- PR 1: the sender gets a second way out, "this request with the body in this file". The app uses `URLSession`'s upload
  from file; tests use a fake; Linux builds keep compiling. Same headers; the server still gets a Content-Length.
- PR 2's key: `upload-<item id>-<try>`. The item id is already a random UUID and the file never changes. `try` is saved
  in the item, 0 when missing, and goes up on *Send again* before the send. Only `/attachments` gets a key.
- PR 2 must follow PR 1. Images get the key in PR 2; only their memory waits for PR 3.
- Images that need converting (HEIC) still go through memory: they are decoded anyway.

## Items already on Igor's devices

Nothing moves. Same folder, same item file, same message id.
- A waiting item sends as before. Its first keyed upload may store one unused copy if the old build's answer was lost;
  the message still lands once.
- A refused item stays refused until *Send again*.
- An older build ignores `try` and may drop it. Going back up could then reuse a key within 24 hours: the harm is at
  most an old ref, and the message id still stops a double message.
- Thread actions stay in their own setting, untouched.

## Memory and safety

- **Share extension:** it never sends; it copies the file without reading it. No change and no new code linked there.
- **wasm:** these files are in ContextCore, outside ChatWireKit and BoardCore. BugKit stays out of ContextCore. If a
  `chatWireSources` file does change, Larry runs `just wasm-test`.
- **Logs:** size, type, status and "replay" only. Never the name, key, body or ref.
- **Redirects:** a redirected upload must not carry the file elsewhere. Today's sender follows redirects; check whether
  PR 1 should refuse them. A request to another host is the risk.

## Tests

Host: no read of the file in PR 1 (the store's whole-file read is not called); lost answer then replay gives one ref;
409 then 200; 409 never refuses; *Send again* key differs and survives a relaunch; missing `try` decodes; file deleted
before, during and after upload; 100 MB boundary; an old item file from before the change. Simulator: the fake Cockpit
with a slow upload, memory measured on a 100 MB file before and after. Phone: one large share, Wi-Fi dropped partway.

## Order with the open lanes

- **Share card #1620** changes the card and `AppModel`, not the sender. It shares the chat spec, `02-larry.md` (since split into `02-larry-*.md`),
  `TESTING.md` and `fake-cockpit.py`: start PR 1's docs after it merges.
- **Widget and wrong-count fix** change `ChatModel` and chat views. These PRs don't, so code can run beside them;
  `02-larry.md` will clash, so merge one at a time.
- **Tracing** will add a header to Cockpit requests in Grabber. It touches the same transport: PR 1 first or tracing
  first, not both at once. Its Cockpit-only header rule and the redirect check should be one piece of code.

## Decided (Larry, engineering, 2026-12-03)

- Option A. `ffmo` is closed as not adopted.
- Uploads refuse redirects, in PR 1: the Cockpit never redirects there, and one could carry a credential elsewhere.
- The Cockpit's "still running" 409 will carry `"code": "in_flight"`. **Not in cockpit main at `945726b`.** PR 2 matches
  that code alone and starts only once it is there.
- Any other 409 is a refusal, and no 409 may lose the file. Today a refused **file** stays with *Send again*, but a
  refused **image** has no *Send again* (`canSendAgain` is files only). So PR 2 also gives an image refused by a 409
  *Send again*.
- PR 1 starts after #1620 merges. A 100 MB file's memory is measured before and after. PR 3 only if that justifies it.
- A new lane, unsent words (`context-grabber-0gon`), also works in chat: check its files before PR 1.

## PR 1 as built (stories 1772–1774)

- Measured on the host against a real HTTP server, sending a 100 MB file item (`InboxUploadLiveTests`, three runs
  each): before, the footprint grew 111–115 MB; after, 1–2 MB. No PR 3 for files; images keep their in-memory path.
- URLSession's upload from a file that isn't there sends an empty body instead of failing (seen live), so the app's
  upload checks the file first and a file gone while it went up is refused as unreadable, not retried.
- A 3xx to an upload is answered as itself and waits. The whiteboard handoff uses the same upload transport. Message
  posts still follow redirects.
