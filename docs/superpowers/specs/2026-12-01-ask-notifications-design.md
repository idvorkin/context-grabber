# A new Cockpit ask notifies Igor (proposal)

Status: proposal, for Igor to pick (Larry's ask f0918b2e158d, from Igor 2026-12-01 05:57). Nothing is built until he
picks.

## Summary

When Larry files a decision for Igor (an open ask in his Cockpit Inbox), the phone and the iPad show a notification
within seconds, even when Grabber isn't running. Tapping it opens Grabber on that ask. Today the app sends no
notifications at all, so an ask waits until Igor happens to open the Inbox.

## Goals and non-goals

- Goal: a new open ask reaches Igor's lock screen fast and reliably, including when the app was closed or swiped
  away.
- Goal: a tap opens that ask, not just the app.
- Goal: no ask text leaves the Cockpit except to Apple's push service on its way to Igor's own devices.
- Non-goal: notifications for chat replies, builds or bugs (they could ride the same path later).
- Non-goal: answering the ask from the notification itself (a later step: notification actions).

## The options

**(a) A push from the Cockpit.** When an ask is filed, the Cockpit sends an alert push through Apple's push service
straight to each of Igor's devices. The app registers for pushes at launch and tells the Cockpit its device
address.

**(b) Background refresh plus a local notification.** The app asks iOS to wake it now and then, checks the Cockpit
for new asks, and posts a notification itself.

**(c) An iCloud subscription.** The Cockpit writes a small "new ask" record to the app's iCloud container, and the
app subscribes to new records, so Apple's iCloud sends the alert. The app already uses iCloud.

| | (a) Cockpit push (recommended) | (b) Background refresh | (c) iCloud subscription |
|---|---|---|---|
| App closed or swiped away | Shown: an alert push is displayed by iOS itself and doesn't need the app to run | Doesn't run: iOS decides when refresh runs, and a swiped-away app gets none until opened again | Shown, like (a) |
| Delay | Seconds | Unbounded: iOS picks the time, often hours, and may skip days | Seconds to minutes; Apple says it coalesces subscription notifications |
| Signing and provisioning | Adds the push capability (`aps-environment`). Development builds use Apple's sandbox push server, production builds the live one. Automatic signing renews the profile on the next build | None | iCloud already adds push to the app. Needs a new iCloud container for asks (the only one today is BugKit's report container) |
| A secret to hold | An Apple push key (.p8) on the Cockpit, which signs each push | None | An iCloud server-to-server key on the Cockpit, which can only write the public database |
| Cockpit side (Larry) | Store each device's address; on a new ask, send one push per device; drop addresses Apple reports dead | Nothing (the app reads `GET /asks`) | Write a record per new ask to the container's public database |
| App side | Register at launch, send the address, open the ask on tap | A scheduled refresh task, read the asks, post a local notification | Create the subscription once, open the ask on tap |
| Privacy | Ask title goes to Igor's devices via Apple's push service | Stays between the app and the Cockpit | The public database is readable by any install of the app, so the record could carry only the ask's id, and the title wouldn't show on the lock screen |
| Tap opens the ask | Yes: the push carries the ask's id, and the app opens it like `grabbernative://chat?thread=<ask id>` (asks are Cockpit threads) | Yes | Yes, by id only |
| Risk | Development vs production mismatch: a development build's address only works with the sandbox server, so the Cockpit has to send each address to the server it came from | The feature doesn't work when it matters | Two Apple systems (iCloud and push) to debug, plus a container to set up in both environments |

Sources (Apple, via sosumi.ai): background refresh runs when "the system decides the best time" and gives the app up
to 30 seconds (Choosing Background Strategies for Your App). Background pushes are "low priority … the system doesn't
guarantee their delivery", and "if something force quits or kills the app, the system discards the held
notification" (Pushing Background Updates to Your App); this is why (a) and (c) must be *alert* pushes, not silent
ones. Push servers: `api.sandbox.push.apple.com` for development, `api.push.apple.com` for production (Sending
Notification Requests to APNs). iCloud subscriptions: "the system coalesces notifications, don't rely on them for
specific changes" (CKQuerySubscription).

## Recommendation: (a), a push from the Cockpit

It's the only option that is both fast and works with the app closed, and the Cockpit already knows the moment an ask
is filed. (b) fails the one case that matters (Igor isn't in the app). (c) works but adds an iCloud container and
can't safely carry the ask's title.

## What Igor would see (for (a))

- The first launch after the update asks once to allow notifications. Saying no leaves everything as today.
- A new ask shows on the lock screen as "Larry needs a decision" with the ask's question, within seconds, on every
  device signed in, whether Grabber is open, in the background or closed.
- Tapping it opens Grabber on that ask's card, ready to answer.
- Answering the ask on any device (app, web Cockpit, a card on the board) clears the notification from the other
  devices on their next open; it never re-notifies an ask already answered.
- If a device can't be reached (off, no network), Apple holds the notification and delivers it later; an ask
  answered meanwhile may still show once.

## Acceptance criteria (for (a))

- Given notifications are allowed and Grabber is swiped away, when Larry files an ask, then within 10 seconds the
  phone shows its question, and a tap opens that ask.
- Given a development build and a production build of the app, each receives its own push (no cross-environment
  failure).
- Given notifications were declined, when an ask is filed, then nothing is shown and the Inbox still lists it.
- Given an ask is answered before the push arrives, when Grabber opens, then the ask shows as answered.

## Igor-only steps if he picks (a)

- Create an Apple push (APNs) key in the developer account (Certificates, Identifiers & Profiles → Keys); it is
  downloaded once, and goes to the Cockpit, never the repo or the thread.
- Allow notifications on each device after the update.
</content>
</invoke>
