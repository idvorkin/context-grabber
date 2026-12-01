# Notify Igor when a new Cockpit ask arrives

**Proposal for Igor's choice.** Larry relayed the request in ask f0918b2e158d on 2026-12-01 at 05:57. Work starts
after Igor picks an option.

When Larry files a new open ask in Igor's Cockpit Inbox, Grabber should alert Igor on his iPhone and iPad, even
when the app is closed or force-quit. Tapping the alert opens that specific ask. Grabber already sends local
notifications for chat replies and held calls. New asks have no alert today.

## Options

| | (a) Cockpit APNs alert | (b) Background refresh and local alert | (c) CloudKit subscription |
|---|---|---|---|
| App closed or force-quit | iOS can display a delivered alert without running Grabber, including after a force-quit. | iOS may run a refresh while Grabber is closed. Swiping it away prevents refresh until Igor reopens it. | A visible subscription alert can display without running Grabber. A silent push needs the app to run. |
| Latency | The Cockpit sends when an ask is filed. Seconds are the target with immediate delivery enabled. APNs and iOS control arrival and display. | iOS picks the refresh time, so there is no delivery deadline. | CloudKit can coalesce changes or omit payload data. There is no per-ask delivery deadline. |
| Signing and credentials | Add Push Notifications (`aps-environment`) and update provisioning. The Cockpit holds a sandbox `.p8` key for Igor's development builds and a production key if production delivery is included. Each key signs the provider authentication token. An existing dual-environment team key is also supported. | Uses Chat's existing background refresh and notification authorization. | Set up a separate CloudKit container and its schema and confirm push provisioning. The Cockpit's server-to-server key can access the public database. |
| Cockpit work | Enroll and revoke device tokens. When an ask is filed, send only to Igor's currently approved tokens, using the endpoint and credential for each token's environment. Remove tokens APNs reports invalid. | None. Grabber can read the existing Inbox. | The public-database proposal would write a record per new ask. |
| App work and tap | Register with APNs, submit the token over the tailnet for Igor's approval, and open the exact ask by ID on tap. | Extend Chat's refresh to detect new asks and post a local alert that opens the exact ask by ID. | Subscribe to records and configure a visible alert. A tap can identify the exact ask only when it has a usable ID. CloudKit cannot promise an alert with an ID for every ask. |
| Privacy | Apple receives generic alert text and the ask ID for routing. The question is fetched from the Cockpit on the tailnet after a tap. | Fetch over the tailnet and display a generic local alert. | Public records expose ask IDs and filing activity to other installs even with generic alert text. That metadata must stay private. |

For remote alerts, iOS can present the alert itself. A force-quit prevents automatic background launch. iOS also
schedules refresh at its discretion. [Remote notification handling](https://sosumi.ai/documentation/uikit/uiapplicationdelegate/application(_:didreceiveremotenotification:fetchcompletionhandler:)) · [Background refresh](https://sosumi.ai/documentation/backgroundtasks/choosing-background-strategies-for-your-app)

APNs is best effort and may retain just one pending alert per app on an offline device. Scheduled Summary and Focus
can defer visible alerts. [APNs delivery and endpoints](https://sosumi.ai/documentation/usernotifications/sending-notification-requests-to-apns) · [iOS notification settings](https://support.apple.com/guide/iphone/change-notification-settings-iph7c3d96bab/ios)

CloudKit can omit data from a subscription push, and the public database is readable by the app's users.
[Query subscriptions](https://sosumi.ai/documentation/cloudkit/ckquerysubscription) · [Public database](https://sosumi.ai/documentation/cloudkit/ckcontainer/publicclouddatabase)

## Recommendation

Choose (a). The Cockpit knows when an ask lands and can send an alert that iOS can show after a force-quit.
Polling depends on an app wakeup. The public CloudKit option exposes private filing activity and cannot reliably
identify each ask from an alert.

## What Igor would see with (a)

- Igor approves each installation from the Cockpit's operator side after it enrolls over the tailnet. Only Igor
  can approve or revoke it. An approved device can receive alerts off the tailnet. Revocation or an invalid token
  stops future sends to that token. A replacement token needs approval.
- Grabber uses the device's existing app-wide notification permission. iOS prompts during setup only if the
  permission is undecided. Igor can change a previous denial in Settings.
  [Notification authorization](https://sosumi.ai/documentation/usernotifications/asking-permission-to-use-notifications)
- The alert says “Larry needs a decision.” The lock-screen preview contains only generic text even with Show
  Previews set to Always. If the device is offline, Apple may deliver a pending alert later. Open asks remain in
  the Inbox even if their alerts never arrive.
- A tap opens the ask with the ID from the alert. An open ask is ready to answer. An answered ask shows the recorded
  answer. If the Cockpit is unreachable, Grabber shows a copyable error and lets Igor retry opening the same ask.

## Acceptance criteria for (a)

- With Grabber force-quit on an online, approved phone, immediate lock-screen alerts enabled, and Focus inactive,
  target a generic alert within 10 seconds of filing. APNs can still delay or miss delivery.
- Tapping opens the exact ask when it has a different parent thread, shares a thread with another ask, or has no
  thread. If the ask was answered before the tap, it opens read-only with its answer. If the Cockpit is unreachable,
  Retry keeps the same destination.
- Existing permission needs no new prompt. Denied permission suppresses the alert while the ask stays in the
  Inbox. Unapproved or revoked installations receive no new sends.
- An approved development build receives its alert through the APNs sandbox with a sandbox-capable credential.
  If production delivery ships, verify a production-signed build through production APNs with a
  production-capable credential as well.
  [APNs signing keys](https://sosumi.ai/documentation/usernotifications/establishing-a-token-based-connection-to-apns)

If Igor picks (a), he supplies the Cockpit with the sandbox key and, if needed, a separate production key.
He approves his devices and enables alerts where needed. Keep the private keys on the Cockpit.
