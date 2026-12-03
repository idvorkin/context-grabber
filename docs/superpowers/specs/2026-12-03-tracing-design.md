# Tracing: see which step was slow, from the app into the Cockpit

From Igor (2026-12-03, Cockpit thread igor2-88g.2026). The library is BugKit 0.4.0's tracing, off unless an address is
set. Bead context-grabber-6fhl. Agreed by Larry for Igor, 2026-12-03.

## Goals
- Opening the app and talking to Larry show as timed steps in the trace viewer.
- A chat step continues into the Cockpit as one trace.
- Tracing never slows the app, shows an error or files a report.

## Non-goals
- Frames (the meters come later), the whiteboard, the share card, widgets, the watch, calls, and metrics.

## What Igor sees
- Settings has a **Tracing** row: *Off*, or *On* when an address is set, with the address field. Empty means off.
- Igor's own builds start with his address, from a private file that is never committed. It is inside the built app, so
  whoever has the app file can read it. Any other build starts empty.
- An address Igor clears stays cleared across updates.
- A wrong address leaves tracing off, and the row says so.
- A change takes effect at the next launch. The row says that.
- With the collector out of reach, nothing else in the app changes.

## What goes out
- Steps: app launch to first screen, chat list read, thread read, message send, and file upload.
- For each: how long it took, the kind of request, the route written in the app (never the thread's key), the status
  code, and how many bytes were sent.
- Never: message text, names, thread keys, file names, audio, keys or whole addresses.
- Only requests to the Cockpit carry the trace's id.

## Acceptance
- No address: no request to any collector.
- An address: one launch makes one launch step, and one sent message makes one send step with the Cockpit's answer code.
- A cancelled read is marked cancelled, not failed.
- Nothing Igor typed appears in what is sent.
