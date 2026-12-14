# An error on screen files a report by itself

Status: decided by Igor on 2026-11-14 (idvorkin/bug-kit#119), for #876. Stories 155–157; Health locked with the phone (#1671), story 446.

## The idea in one line

Every error Grabber Native shows, in the app or in the share sheet, reaches the Mac as an automatic report without
anyone copying it, once per kind of error every 10 minutes, except the errors this spec names as filing nothing.

## Why

Igor, from the iPad (#876): "Failures anywhere should auto log bugs. E.g., if you didn't get this bug from the [share]
sheet that should've auto logged." He had copied the share sheet's dictation error and filed it by hand. Most errors
he sees, he does not have time to report, so they are never fixed.

## What happens

- **An error appears.** Any error on screen with its Copy error button (every user-visible error in the app is one)
  saves an automatic report when it first shows: no dialog, no screenshot, and nothing on screen changes. The report
  says what Copy error would have copied (the message, where it happened, the build and the state), which screen it
  was on, the session log, and what was on screen (its accessibility tree). The Mac's listener files it as an
  *Automatic report: <where it happened>* issue, labelled `auto`, like the call's automatic reports.
- **The same error again.** Each kind of error (where it happened, the context Copy error shows, such as sending a
  chat message) files at most once every 10 minutes, even across a relaunch. A repeat is noted in the session log and files nothing.
- **Errors that are expected file nothing.** They still show, with Copy error, exactly as before:
  - every error shown while the phone has no network: offline, a failed send or load is expected, not a bug;
  - *Health is not available on this device*: the device has no Health, which no fix can change;
  - a chat read that failed because the device's own connection was down (*The Internet connection appears to be
    offline*), even when the app had not yet noticed it was offline (#1268: the iPad waking);
  - a board link that can't open because this build has no iCloud (the Mac's own build): the board lives on the device
    that drew it, which no fix in the app can change (#1254).
- **Health locked with the phone files nothing and shows nothing.** iOS encrypts Health while the phone is locked,
  and every question asked then fails with *Protected health data is inaccessible* (#1671: Igor locked the phone a
  tenth of a second into a foreground grab, and all 31 questions failed and filed a report). That is the phone working,
  not a failure, so the grab is *phone locked*: no error shows, no report is filed, and the session log has one
  `health_locked` event saying how many questions it turned away. Today keeps the numbers it showed before. If the
  lock hits only during the week, the app shows today's fresh numbers alongside the last good week. The saved grab,
  the usage tile, the daily strip's Health readings, shares, and Larry's context keep using the last completed grab.
  When the phone is already locked at the start, the app asks Health nothing and logs zero questions. The grab runs
  again when the phone unlocks or the app next comes to the front, without showing Health's access sheet. If the
  phone is already unlocked when the blocked grab ends, the app tries again immediately once. If that attempt is
  blocked too, the app waits for an unlock or another foreground refresh. While it waits, Today's 30-minute grab stays
  quiet. If the grab after the unlock can't run without Health's access sheet (Health would ask, or can't say whether
  it would), or Health turns it away for a reason other than the lock, the wait ends there and the 30-minute grab goes
  on as usual, so Today never stays stale until a manual grab. Any other Health error in the same grab still shows and
  files as before, counting only those questions.
- **The Cockpit away for a moment files nothing; away for minutes files once.** A read of the chat list or a thread
  that fails because the Cockpit can't be reached (it answered a server error, any 5xx, most often 502, 503 or 504 from
  the proxy in front of it; or the request timed out, could not connect, or lost its connection midway) shows the
  chat spec's *Cockpit not answering* banner with Copy error, and the app keeps reading again. It files no automatic report unless such failures go on, with no read getting through, for 2 minutes;
  then it files one report for that outage, saying how long it has lasted and how many reads failed, and no more until
  a read gets through. Any read that gets through ends the outage. A pause of over a minute with no read (the thread
  closed, the app in the background) starts the count again. Why: on 2026-11-22 the Cockpit answered 502 to one poll
  in a hundred for hours, each blip healed on the next poll 4 seconds later, and each filed a report (#1245–#1253,
  #1259). Any other failed read (the Cockpit answered 404, or an answer the app can't read) files at once, as before.
  A board's turn that can't reach Larry the same way (a 5xx, a timeout, no connection) is the same blink: the board
  says *Larry couldn't be reached* with Copy error as before and files nothing, unless turns keep failing that way for
  2 minutes, with no turn reaching him and no pause of over a minute between them; then it files one report for the
  outage. Why: on 2026-11-25 one turn got a 502 and the next, 12 seconds later, reached him, and the one blip filed
  #1450. A turn that fails because the device's own connection is down never files; a turn the Cockpit refuses (a
  4xx), or whose answer the app can't read, still files at once.
- **The share sheet.** An error on the share card files too (the first was its mic's, #1135, before the mic was taken
  off the card). The share sheet is its own small
  program with no network of its own, so it keeps the report in the space it shares with the app; the next time the
  app opens or comes to the front, the app takes the report and sends it to the Mac through iCloud like its own. The
  share sheet keeps its own session log there too, so the report carries what the share card did. Its two older error
  lines are Copy error problems too, and so file themselves (bead context-grabber-0d7g, 2026-12-08): *what was shared
  could not be read* (the context names reading the shared item, the state says what was shared and how far it got)
  and *the Inbox could not be written* (the context names adding to the Inbox, the state says where it was going).
  A share of a type the card doesn't read (a contact, a location) shows its message as a copyable problem that
  doesn't file, since it is no failure; every real read or write failure files.
  The recent chats being out of reach stays a small line with Copy and Retry: that is normal offline, not a bug.

## One look for every error

Added 2026-12-14, from the UI review of 2026-12-13 (its finding 6, *Errors*, chosen by Igor; story 5000). Errors came
in three looks: a red line with a warning triangle and *Copy error*, a grey paragraph of raw system text with nothing
to copy (the Boards list's iCloud error), and a few screens' own cards. Now every error has the same look:

- **One card.** A red line with the warning triangle, a short plain sentence saying what went wrong and what happens
  next, and *Copy error* under it. It is the same card on every screen.
- **The system's text is behind Copy.** The raw error (CloudKit's paragraph, an HTTP status, a server's message) is
  not on screen. *Copy error* copies the sentence, where it happened (the screen and the operation), the build, and
  the state that explains it, the raw error included.
- **What is not an error keeps its own look.** A status line (*Not run yet*, *Not sent yet*, *Caught up*), a hint
  about a choice (the drill's *Misses first needs the ledger*), or a fact about the device (*Health lives on your
  phone*) is not an error, and stays grey or orange without *Copy error*.
- **Filing follows the rules above.** The card files a report as any error does, except where this spec says an
  error is expected. The Boards list's sync error:
  - *This build cannot reach iCloud* and *Not signed into iCloud* file nothing: no fix in the app changes them.
  - *Boards aren't syncing right now*, while the sync is still trying again by itself (story 1093), files nothing: a
    refusal iCloud heals on the next try is a blink, as the Cockpit's are.
  - *Boards stopped syncing* after the eighth failed try in a row, about twenty minutes, files once: by then it is
    not a blink. A sync that gets through takes the card away.
- **Where this stands.** The Boards list was the first screen moved (story 1376). The call and the Cockpit page
  follow (stories 1833-1836), each filing what it filed before, which is nothing from the card itself:
  - *The call's ending* (it failed, or a held call timed out): the one card under the captions, the reason as its
    sentence; Copy error carries the call's diagnostics (its events, the backend, the bridge). The call already files
    its own report when it goes wrong (story 248), so the card files nothing more.
  - *A trouble line during the call* (the mic hears nothing, the bridge is slow): the one card above the captions,
    in red rather than orange, while the trouble lasts; Copy error carries the diagnostics. It files nothing: the
    call's own report covers it.
  - *Live heart rate on calls* that couldn't start or end: the one card under the call line, not a grey line with a
    hidden Copy. It files nothing: Exercise Analyzer missing is no bug, and the call goes on.
  - *Can't reach the Cockpit*: the page keeps its dark panel (the title, the Tailscale hint, the address, *Try
    again*), and the error under it is the one card; Copy error carries the address and the session log's name. It
    files nothing: the Cockpit away is the chat spec's outage, which files on its own terms.

## Not in this change

- A switch to turn self-filing off. Igor asked for every error.

## Acceptance

- An error on screen in the app, other than one this spec says files nothing, saves one automatic report for its kind
  of error; the session log has
  `bug_report_auto` with that kind as its reason.
- The same kind again within 10 minutes saves nothing; the log has `bug_report_auto_skipped`.
- An error shown while offline, or *Health is not available*, saves nothing; the log has `bug_report_auto_skipped`
  with `auto_file: false`.
- A grab blocked by the lock clears any previous Health error. If the same grab also had another Health failure,
  that one alone shows and files. If Health answers every question, Today and the week update as usual and the log
  has no `health_locked` event.
- A chat read that fails once with HTTP 502 (or any 5xx, a timeout, a refused or dropped connection) and then reads fine saves
  nothing; a thread that had loaded shows no banner for that one blip (the chat spec's *Cockpit not answering*), and the
  log has `chat` `cockpit_outage` `ended` with `filed: false`.
- Chat reads that keep failing that way for 2 minutes save one automatic report for the outage, and none more until a
  read gets through; the log has `chat` `cockpit_outage` with `filed` and the outage's length and failures, and
  `ended` when a read gets through.
- A chat read that fails because the device's own connection is down saves nothing, however long it lasts.
- A board turn that fails once to reach Larry with HTTP 502 (or any 5xx, a timeout, a refused or dropped connection)
  and whose next turn reaches him saves nothing; the board still showed *Larry couldn't be reached* with Copy error,
  and the log has `whiteboard` `cockpit_outage` `ended` with `filed: false`.
- An error on the share card is saved in the shared space; the app's next launch or foreground takes it into its own
  reports (`bug_report_adopted` in the app's log), and it is queued for iCloud like any report.
- The Boards list with iCloud failing shows the one error card: a short sentence and Copy error, no raw CloudKit text
  on screen; Copy error carries CloudKit's text, the step and the failures in a row. While the sync still tries again
  by itself nothing is saved; after the eighth failure in a row one report is saved; without iCloud (signed out, a
  build with no iCloud) nothing is saved.
