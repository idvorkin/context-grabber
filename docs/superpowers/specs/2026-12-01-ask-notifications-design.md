# Notify Igor when a new Cockpit ask arrives

**Proposal for Igor's choice.** Larry relayed the request in ask f0918b2e158d on 2026-12-01. Build after Igor picks.

Alert Igor on his iPhone and iPad when any new open ask lands in his Cockpit Inbox, including a keyring pairing
approval. Tapping opens that ask's card. Grabber already requests notification permission and uses background
refresh to post local alerts for chat replies. It also sends held-call notices.

## Options

| | (a) Cockpit APNs alert (recommended) | (b) Background refresh and local alert | (c) CloudKit subscription |
|---|---|---|---|
| Closed or force-quit | iOS can show a delivered alert in either state. [Remote alerts](https://sosumi.ai/documentation/uikit/uiapplicationdelegate/application(_:didreceiveremotenotification:fetchcompletionhandler:)) | iOS may run a refresh while Grabber is closed. Force-quit blocks refresh until reopened. | iOS can show a visible subscription alert in either state. |
| Latency | Usually within seconds on an online device set to immediate delivery. Delivery is best effort. | iOS chooses when to run `BGAppRefreshTask`. There's no delivery deadline. [Background refresh](https://sosumi.ai/documentation/backgroundtasks/choosing-background-strategies-for-your-app) | CloudKit can combine changes and omit payload data, so an alert may lack the ID needed to open the exact ask. [Query subscriptions](https://sosumi.ai/documentation/cloudkit/ckquerysubscription) |
| Signing and credentials | Add Push Notifications (`aps-environment`) and update provisioning. The Cockpit keeps the `.p8` key that signs its provider token. New keys are environment-specific. Use sandbox for Igor's development builds and production if production delivery ships. | Reuses Chat's existing refresh and notification authorization. | Add an ask record type to the chosen container, confirm push provisioning, and set up a Cockpit server-to-server key for the public database. |
| Cockpit work | Manage approved installations and send to their current tokens when any new open ask lands. Match each token to its APNs environment and drop invalid tokens. | None. The Inbox already lists open asks. | Write a record per new open ask. |
| App work | Register with APNs, submit or refresh the token over the tailnet, and open the ask card by ID. | Extend Chat's refresh to check for new open asks and post a local alert that opens the card by ID. | Subscribe and configure a visible alert. Open the card when the alert identifies the ask. |
| Privacy | APNs gets generic text and the ask ID. Grabber fetches the question over the tailnet. | Fetch over the tailnet and display generic text. | Public records reveal ask IDs and filing activity to other app users. |

APNs can delay or drop an alert and may keep just one pending per app on an offline device. Scheduled Summary and Focus
can also defer display. [APNs delivery](https://sosumi.ai/documentation/usernotifications/sending-notification-requests-to-apns) · [iOS notification settings](https://support.apple.com/guide/iphone/change-notification-settings-iph7c3d96bab/ios)

## If Igor picks (a)

- Igor approves each installation after it enrolls over the tailnet. It can receive alerts off the tailnet. A
  verified replacement token inherits that installation's approval. Revoked installations receive no new sends.
- Reuse app-wide permission and prompt only if undecided. When alerts are enabled, a newly filed open ask can show
  “A decision is waiting” even after a force-quit. Previews stay generic. With alerts denied or missed, open asks
  still appear in the Inbox.
  [Notification authorization](https://sosumi.ai/documentation/usernotifications/asking-permission-to-use-notifications)
- An existing Inbox link (`larry://inbox/<key>`) opens a chat by key. The alert uses the ask's own ID to open its
  card, even when its parent chat has a different ID, the chat is shared, or there is no chat. An answered ask
  opens read-only with its recorded answer. If the Cockpit is unreachable, a copyable error offers Retry for the
  same ask.
- Verify delivery on a development build through sandbox APNs. If production delivery ships, verify it on a
  production-signed build with the matching APNs endpoint and credential. Apple also supports existing
  dual-environment team keys. Igor keeps the keys on the Cockpit.
  [APNs signing keys](https://sosumi.ai/documentation/usernotifications/establishing-a-token-based-connection-to-apns)
