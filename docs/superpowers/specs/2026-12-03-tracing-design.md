# Tracing: see which step was slow, from the app into the Cockpit

From Igor (2026-12-03, Cockpit thread igor2-88g.2026). The library is BugKit 0.4.1's tracing. Bead
context-grabber-6fhl. Agreed by Larry for Igor, 2026-12-03. On by default since 2026-12-04 (Igor via Larry, bead
context-grabber-9q7x): the collector is the Cockpit's own host on port 8318.

## Goals
- Opening the app and talking to Larry show as timed steps in the trace viewer.
- A chat step continues into the Cockpit as one trace.
- Tracing never slows the app, shows an error or files a report.

## Non-goals
- Frames (the meters come later), the whiteboard, the share card, widgets, the watch, calls, and metrics.

## What Igor sees
- Settings has a **Tracing** row: *Off*, or *On* when an address is set, with the address field. Empty means off.
- Tracing is on by default. Until Igor sets an address, the collector is the Cockpit's own host with its port swapped
  to 8318, where the Cockpit's machine serves the trace collector's intake. The address field shows that address. The
  app carries no collector hostname of its own: change the Cockpit and the default follows it.
- With no Cockpit address, tracing is off, and the default is empty.
- An address Igor types wins over the default, and one he clears stays cleared (off) across updates.
- A wrong address leaves tracing off, and the row says so.
- A change takes effect at the next launch. The row says that.
- With the collector out of reach, nothing else in the app changes.
- A simulator or Mac build traces only when its launch names a collector for the test; it ignores the saved address
  and the default, so a test never sends to a real collector.

## What goes out
- Steps: app launch to first screen, chat list read, thread read, message send, and file upload.
- App launch is only a launch Igor opens; when iOS wakes the app in the background, no launch step is sent.
- A chat list read is timed only when Igor waits for it: at launch, opening the list, pulling it, and the retry after
  a failed read. Other reads (after a send, coming back to the app, the watch's, the background check's) are not, and
  when one fails the session log says so instead.
- For each: how long it took, the kind of request, the route written in the app (never the thread's key), the status
  code, and how many bytes were sent.
- Never: message text, names, thread keys, file names, audio, keys or whole addresses.
- Only requests to the Cockpit carry the trace's id.

## Acceptance
- No address saved and a Cockpit: steps go to the Cockpit's host on port 8318.
- An address cleared, or no Cockpit: no request to any collector.
- An address: one launch makes one launch step, and one sent message makes one send step with the Cockpit's answer code.
- A cancelled read is marked cancelled, not failed.
- Nothing Igor typed appears in what is sent.
