# Feeding Larry: the Larry widget

Decisions and chats on the home screen, and a widget tap that lands wherever the app is.

One of the *Feeding Larry* journey's files; the [journey table](README.md) lists them all, and persona and format are described there.

---

### User Story 1781:

- **Summary:** My decisions and chats on a large widget
- **Status:** built in d1b1c4979; host-tested (LarryWidgetSnapshotTests); seen on the iPhone and iPad simulators, light and dark (LarryWidgetUITests); not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027)

#### Use Case:
- **As** Igor, looking at my iPhone or iPad home screen
- **I want** to see the waiting decisions and my recent chats
- **so that** I know whether Larry needs me without opening anything

#### Acceptance Criteria:
- **Scenario:** The large widget
- **Given:** two decisions open, the Larry widget in its large size, and Grabber has just read the Cockpit
- **When:** I look at the home screen
- **Then:** it shows 2 decisions, the newest one's title, and up to four chats with who spoke last and how long ago, the unread ones marked

### User Story 1782:

- **Summary:** A chat on the widget opens that chat
- **Status:** built in d1b1c4979; host-tested; the tap and its link tested on the iPhone simulator, the link on the iPad's (LarryWidgetUITests); not yet on a device; the large widget's chat-tap flake fixed in 2117e1f49 (bead context-grabber-j1ls): `testTheLargeWidgetShowsDecisionsAndChatsAndEachTapLandsDirectly` passed 20 of 20 repeats on the iPhone 17 simulator at low load and 20 of 20 with two thirds of the Mac's cores kept busy, 2026-12-11
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027); bead context-grabber-j1ls (the UI test tapped the widget's chat while SpringBoard was still closing Grabber, and under load the tap was lost)

#### Use Case:
- **As** Igor, seeing a chat on the Larry widget
- **I want** a tap on it to open that chat
- **so that** I never find my way there from a list

#### Acceptance Criteria:
- **Scenario:** Tapping a chat
- **Given:** the Larry widget showing a chat
- **When:** I tap it
- **Then:** that chat opens, and neither the chat list nor the home screen of Grabber shows on the way

### User Story 1783:

- **Summary:** The decision on the widget opens its card
- **Status:** built in d1b1c4979; the tap tested on the iPhone simulator (LarryWidgetUITests); not yet on a device; the fix for words carried to another decision's card, bead context-grabber-rr2y, is in 1b4c18a62 and passed on the iPhone 17 simulator in the pipeline's review turn, not yet run by the lane
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027); bead context-grabber-rr2y (words typed on one decision's card stayed when another's opened over it)

#### Use Case:
- **As** Igor, seeing the newest decision's title on the large Larry widget
- **I want** a tap on it to open that decision
- **so that** I can answer at once

#### Acceptance Criteria:
- **Scenario:** Tapping the decision
- **Given:** the large Larry widget showing a decision's title
- **When:** I tap it
- **Then:** that decision's card opens directly

### User Story 1784:

- **Summary:** The decisions count opens Decisions
- **Status:** built in d1b1c4979; host-tested; the tap tested on the iPhone simulator, the link on the iPad's (LarryWidgetUITests); not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027)

#### Use Case:
- **As** Igor, with decisions waiting
- **I want** a tap on the widget's count to open Decisions
- **so that** I see them all

#### Acceptance Criteria:
- **Scenario:** Tapping Decisions
- **Given:** the Larry widget on my home screen
- **When:** I tap *Decisions*
- **Then:** the Decisions screen opens, and the chat list never shows on the way

### User Story 1785:

- **Summary:** A new chat from the Larry widget
- **Status:** built in d1b1c4979; the tap tested on the iPhone simulator (LarryWidgetUITests); not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027)

#### Use Case:
- **As** Igor, with something to tell Larry
- **I want** *New chat* on the Larry widget
- **so that** I can start typing in one tap

#### Acceptance Criteria:
- **Scenario:** Tapping New chat
- **Given:** the Larry widget on my home screen
- **When:** I tap *New chat*
- **Then:** a new, empty chat opens directly, the keyboard up

### User Story 1786:

- **Summary:** The Larry widget never shows a made-up 0
- **Status:** built in d1b1c4979; host-tested (LarryWidgetSnapshotTests); not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027)

#### Use Case:
- **As** Igor, glancing at the Larry widget
- **I want** an unknown or old count to look unknown or old
- **so that** a 0 means no decisions wait

#### Acceptance Criteria:
- **Scenario:** An old 0
- **Given:** the widget last read 0 decisions, over an hour ago
- **When:** I look at it
- **Then:** the count is a dash, and how long ago it was read shows in orange

### User Story 1787:

- **Summary:** A trimmed Larry widget in medium
- **Status:** built in d1b1c4979; host-tested; seen on the iPhone and iPad simulators, light and dark (LarryWidgetUITests); not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027); bead context-grabber-gly9 (its UI test read the home screen's widgets straight after the home button, before SpringBoard had drawn the large widget already there, so a medium add read as adding a decision title; it now counts once the page has settled)

#### Use Case:
- **As** Igor, with less room on a home screen
- **I want** the Larry widget in its medium size
- **so that** I still see the count and my top chats

#### Acceptance Criteria:
- **Scenario:** The medium widget
- **Given:** the Larry widget in its medium size, with chats in the Cockpit
- **When:** I look at the home screen
- **Then:** it shows *New chat*, *Decisions* with its count, and two chats

### User Story 2011:

- **Summary:** A widget tap lands when its destination is covered
- **Status:** built in 22ae77274, and 7b60789ee for the screens' owners and the list in front; host-tested (ScreenOwnerTests); by link, for Decisions, a card and a chat, LarryWidgetUITests passed on the iPhone 17 simulator in the pipeline's review turn; 7705f3fa5 adds every tap from a chat opened in the list, in Decisions and in Chat's own iPad window, run by the lane on the iPad (24 of 24) and iPhone (22 of 24, the two failures the fast-tap case below, now expected failures) simulators; not yet on a device; the chat list tap from a chat opened in the list, in Decisions or in Chat's own iPad window, and right after a chat tap, fixed for bead context-grabber-ght3 in 130118598 (LarryWidgetUITests on the iPhone 17 and iPad Pro 11-inch simulators)
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027); bead context-grabber-ght3 (the list tap, fixed)

#### Use Case:
- **As** Igor, with Decisions, a decision's card or a chat open under another Chat screen
- **I want** a widget tap on it to bring it to the front
- **so that** I land where I tapped, not on what covered it

#### Acceptance Criteria:
- **Scenario:** The destination is open under a chat
- **Given:** Decisions, a decision's card or a chat, opened from the widget, with another chat over it
- **When:** I tap that same destination on the widget
- **Then:** it is in front, and the chat over it is gone

### User Story 2012:

- **Summary:** A widget tap closes the sheet that is up
- **Status:** built in 22ae77274; each of the three host-tested (HomeStackTests); Settings only, by link, LarryWidgetUITests passed on the iPhone 17 simulator in the pipeline's review turn, not yet run by the lane; What's new, and the song and its sheet, not run on a simulator; not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027)

#### Use Case:
- **As** Igor, with Settings, What's new or the eulogy song's sheet open in Grabber
- **I want** a widget tap to close it
- **so that** what I tapped is what I see

#### Acceptance Criteria:
- **Scenario:** A sheet is up
- **Given:** Settings without its PaperKit board open, What's new or the eulogy song's sheet is open in Grabber (with
  the board open, story 2060)
- **When:** I tap *Decisions* on the widget
- **Then:** it closes and Decisions is in front; a song that was playing plays on

### User Story 2060:

- **Summary:** A widget tap never throws away the PaperKit board's ink
- **Status:** built in [55aa2eeec](https://github.com/idvorkin/context-grabber/commit/55aa2eeec); `HomeStackTests.testAWidgetsTapNeverClosesSettingsWhileItsBoardHoldsInk` (host) and `ChatLinkDirectUITests.testOverThePaperKitBoardAWidgetTapOrAnyLinkKeepsItsInk` (simulator rung 2, iPad Pro 11-inch (M5), 2026-12-10, failed on the code before it), with `LarryWidgetUITests.testALinkFromSettingsLandsDirectly` still passing there; not yet on a device. Other links (the plain `grabbernative://chat` link, the timer and every other route) already left Settings and the board up before this change; pinned by `HomeStackTests.testEveryOtherLinkLeavesSettingsAndItsBoardUp` (host) and `ChatLinkDirectUITests.testOverThePaperKitBoardAWidgetTapOrAnyLinkKeepsItsInk` and `testOverThePaperKitBoardATimerLinkWaitsBehindIt` (simulator rung 2, iPad Pro 11-inch (M5), 2026-12-10)
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-urvl

#### Use Case:
- **As** Igor, drawing on the PaperKit trial board from Settings
- **I want** a widget tap to leave the board and Settings up, with what I tapped behind them
- **so that** a tap never throws away my ink: the trial board saves nothing

#### Acceptance Criteria:
- **Scenario:** Settings is holding ink
- **Given:** Settings with its PaperKit trial board open
- **When:** I tap *Decisions* on the widget
- **Then:** the board, its ink and Settings stay up, and Decisions is in front once I put them away

### User Story 2013:

- **Summary:** A widget tap never loses a report being written
- **Status:** built in 22ae77274; host-tested (HomeStackTests); by link, LarryWidgetUITests passed on the iPhone 17 simulator in the pipeline's review turn, not yet run by the lane; not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027)

#### Use Case:
- **As** Igor, part way through a problem report, with Chat not open
- **I want** a widget tap to leave the report alone
- **so that** I never lose what I typed

#### Acceptance Criteria:
- **Scenario:** A report is being written
- **Given:** a problem report with my words in it, over Settings, and Chat not open
- **When:** I tap *Decisions* on the widget
- **Then:** the report, its words and Settings stay, and Decisions is open behind them

### User Story 2014:

- **Summary:** A widget tap while a report is over Chat or Settings opens behind it
- **Status:** built in 7b60789ee as a hint only; opens behind the report in d19a65156 (bead context-grabber-lsu3); verified by HomeStackTests, LarryWidgetUITests on the iPhone 17 (23 of 23) and iPad Pro 11-inch (25 of 25) simulators, including testALinkWhileAReportIsWrittenOverAChatOpensBehindIt with GRABBER_CHAT_DRAFTS=fresh, and just test; iPad own-window case is story 2033; not yet on a device. The report-over-Settings case was rewritten in 3b693ef38 (bead context-grabber-kih2). On the iPhone 17 simulator on 2026-12-11, `testALinkWhileAReportIsWrittenOverSettingsOpensBehindIt` passed in the LarryWidgetUITests run (20 passed, 3 skipped).
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-askv (Igor, 2026-12-03, igor2-88g.2027); bead context-grabber-lsu3; bead context-grabber-hr13 (the iPad own-window case, story 2033); bead context-grabber-kih2 (the Settings case's test built Settings over Chat with a plain chat link, which story 738 now makes close Settings: bisected to PR #1719, the test rewritten for Settings over home)

#### Use Case:
- **As** Igor, part way through a problem report over a half-written chat or the home screen's Settings
- **I want** a widget tap to open what I tapped behind the report
- **so that** the tap still lands and I keep the report's words and any unsent chat draft

#### Acceptance Criteria:
- **Scenario:** A widget tap opens a chat behind a report
- **Given:** I have written words in a problem report over a chat with an unsent draft or over the home screen's Settings
- **When:** I tap a chat on the widget, choosing a different one if Chat is already open
- **Then:** the report and its words stay in front. Over Chat, closing the report reveals the tapped chat, and the
  first chat still holds its draft when I reopen it. If Chat has its own iPad window, that window comes forward
  with the tapped chat once the report closes. Over Settings, Cancel reveals Settings, and closing Settings goes
  straight to the tapped chat without showing the home screen or chat list.
- **What's new:** a Larry widget tap while a problem report is being written now opens the chat behind the report
  and keeps both sets of words.

### User Story 2033:

- **Summary:** On the iPad, a widget tap while a report is in Chat's own window stays in that window
- **Status:** built in 29d895534 (the window holding the report takes the app's links); verified on the iPad Pro 11-inch simulator by LarryWidgetUITests (23 of 23, including testALinkWhileAReportIsWrittenOverChatsOwnWindowOpensBehindIt), on the iPhone 17 simulator by the report tests (3 of 3), and by the session log (open_url in Chat's scene, which held the report; the home scene stayed in the background); not yet on a device
- **Spec:** [The Larry widget](../superpowers/specs/2026-12-03-larry-widget-design.md)
- **Issues:** bead context-grabber-hr13; bead context-grabber-vmyc (open: a report in another screen's own window, such as Places, with Chat not in a window of its own, still brings the home window forward)

#### Use Case:
- **As** Igor, on the iPad, part way through a problem report in Chat's own window
- **I want** a widget tap to stay in that window, behind the report
- **so that** the report stays in front and the home window doesn't cover it

#### Acceptance Criteria:
- **Scenario:** On the iPad, the report is in Chat's own window
- **Given:** Chat in a window of its own, half-written words in a chat there, and a problem report with my words in
  it over that chat, in that window
- **When:** I tap another chat on the widget
- **Then:** that window stays in front with the report and its words, and the home window does not come forward;
  when I close the report, the chat I tapped is in that window, and the first chat still holds its words
- **What's new:** on the iPad, a Larry widget tap while a report is up in Chat's own window opens the chat behind the
  report in that window; the home window no longer comes forward over it.

---

## Larry today

The day's plan on the home screen and the Lock Screen: the top three, the decisions waiting, weight against the goal
and the days since a workout, asked of the Cockpit by the widget itself.

### User Story 2061:

- **Summary:** Today's top three, the decisions and my body figures on a Larry today widget, in every size
- **Status:** built in 6bcb0be35; medium's decision row and extra large's Inbox beside the figures in 549d947e6; host-tested (LarryTodayTests, on the fixture of cockpit PR #98's shape); the large widget seen on the iPhone 17 simulator drawing the fake Cockpit's feed (LarryTodayWidgetUITests); the other sizes, light and dark, in LarryTodayPreviews, not yet rendered; not yet on a device
- **Spec:** [Larry today](../superpowers/specs/2026-12-16-larry-today-widget-design.md)
- **Issues:** bead context-grabber-lnky (Igor, 2026-12-16, igor2-88g.2257: "you need to build it into Larry")

#### Use Case:
- **As** Igor, looking at my iPhone or iPad home screen
- **I want** to see today's top three priorities, the decisions waiting, my weight against my goal and the days since my last workout
- **so that** I know what matters today and what waits on me without opening anything

#### Acceptance Criteria:
- **Scenario:** The large widget
- **Given:** the Cockpit's plan has three priorities, two decisions are waiting, I weigh 185 lb against a goal of 180 and my last workout was three days ago
- **When:** I look at the Larry today widget in its large size
- **Then:** it shows "185 lb" under "Weight, goal 180", "3 days" under "Since workout", the three priorities numbered 1 to 3, then the two decisions each with a question mark
- **And:** small shows the decisions count big with the #1 priority under it, medium shows "Today, 2 decisions" and the list, and extra large on the iPad adds an Inbox box beside the figures saying "2 decisions waiting"
- **What's new:** a new widget, Larry today: your top three, the decisions waiting, your weight and days since a workout, on the home screen in every size and on the Lock Screen.

### User Story 2062:

- **Summary:** Larry today on the Lock Screen
- **Status:** built in 6bcb0be35; the rectangular, circular and inline widgets in LarryTodayPreviews, not yet rendered; not yet on a device
- **Spec:** [Larry today](../superpowers/specs/2026-12-16-larry-today-widget-design.md)
- **Issues:** bead context-grabber-lnky

#### Use Case:
- **As** Igor, glancing at my locked phone
- **I want** to see the #1 priority and how many decisions wait
- **so that** a glance is enough

#### Acceptance Criteria:
- **Scenario:** The Lock Screen widgets
- **Given:** a reading with "Ship the widget" first and two decisions waiting
- **When:** I look at the Lock Screen
- **Then:** the rectangular one says "Larry" and "Ship the widget", the circular one a question mark over 2, and the inline one "2 decisions waiting"

### User Story 2065:

- **Summary:** Larry today hides my plan and body figures when the phone hides private content
- **Status:** built in 6bcb0be35; the goal weight hidden too in this branch's review fix; the redacted state in LarryTodayPreviews, not yet rendered; not yet on a device
- **Spec:** [Larry today](../superpowers/specs/2026-12-16-larry-today-widget-design.md)
- **Issues:** bead context-grabber-lnky

#### Use Case:
- **As** Igor, with my phone locked on a table
- **I want** my plan and figures not to show when the phone hides widget details
- **so that** nobody else reads my day off my Lock Screen or home screen

#### Acceptance Criteria:
- **Scenario:** Private text hidden
- **Given:** iOS hides the widget's private content
- **When:** I look at any Larry today widget
- **Then:** no priority, decision title, weight, goal weight or days since the workout can be read; the counts and headings stay

### User Story 2063:

- **Summary:** A decision on Larry today opens its card
- **Status:** built in 6bcb0be35 (opening its chat); its card in 549d947e6; host-tested (LarryTodayTests' links); a decision's tap opening its card directly, with no home screen on the way, on the iPhone 17 simulator (LarryTodayWidgetUITests); not yet on a device
- **Spec:** [Larry today](../superpowers/specs/2026-12-16-larry-today-widget-design.md)
- **Issues:** bead context-grabber-lnky

#### Use Case:
- **As** Igor, seeing a decision on Larry today
- **I want** a tap on it to open that decision
- **so that** I answer it at once instead of finding it

#### Acceptance Criteria:
- **Scenario:** Tapping a decision
- **Given:** "Lunch on Friday: where?" on the widget, its link naming the ask's Cockpit thread
- **When:** I tap it
- **Then:** Grabber opens that decision's card directly, without its home screen on the way

### User Story 2066:

- **Summary:** A priority on Larry today opens the priorities page
- **Status:** built in 6bcb0be35; host-tested (LarryTodayTests' links, LinkRunnerTests' Cockpit page); the hand-off to Safari not yet on a device
- **Spec:** [Larry today](../superpowers/specs/2026-12-16-larry-today-widget-design.md)
- **Issues:** bead context-grabber-lnky

#### Use Case:
- **As** Igor, seeing a priority on Larry today
- **I want** a tap on it to open the Cockpit's priorities page
- **so that** I can change the plan from where it lives

#### Acceptance Criteria:
- **Scenario:** Tapping a priority
- **Given:** the plan's link to its priorities page on the Cockpit
- **When:** I tap a priority
- **Then:** the priorities page opens in Safari

### User Story 2067:

- **Summary:** Larry today never opens a link off the Cockpit
- **Status:** built in 6bcb0be35; host-tested (LarryTodayTests' links); not yet on a device
- **Spec:** [Larry today](../superpowers/specs/2026-12-16-larry-today-widget-design.md)
- **Issues:** bead context-grabber-lnky

#### Use Case:
- **As** Igor, trusting a tap on my home screen
- **I want** a row the feed links elsewhere to open nothing it named
- **so that** a bad feed can't send me to a page I didn't choose

#### Acceptance Criteria:
- **Scenario:** A link off the Cockpit
- **Given:** the feed links a row somewhere other than the Cockpit
- **When:** I tap that row
- **Then:** nothing it named opens; the widget's own tap opens Decisions

### User Story 2064:

- **Summary:** Larry today stays fresh by itself, and a failed read keeps the last one
- **Status:** built in 6bcb0be35; host-tested (LarryTodayTests: a failed read); the widget reading the fake Cockpit on the iPhone simulator (LarryTodayWidgetUITests); the half-hourly refresh and the button not yet on a device
- **Spec:** [Larry today](../superpowers/specs/2026-12-16-larry-today-widget-design.md)
- **Issues:** bead context-grabber-lnky

#### Use Case:
- **As** Igor, with Grabber closed all day
- **I want** the widget to ask the Cockpit about every half hour, and again when I tap its refresh button
- **so that** what it shows is today's, and an outage never shows me a made-up day

#### Acceptance Criteria:
- **Scenario:** A failed read
- **Given:** a reading from 10 minutes ago, and the Cockpit unreachable
- **When:** the widget asks again
- **Then:** it keeps the last reading and says how long ago it was read, in orange once that is over two hours

### User Story 2068:

- **Summary:** Larry today before its first read says so
- **Status:** built in 6bcb0be35; host-tested (LarryTodayTests: a dash before any read); the state in LarryTodayPreviews, not yet rendered; not yet on a device
- **Spec:** [Larry today](../superpowers/specs/2026-12-16-larry-today-widget-design.md)
- **Issues:** bead context-grabber-lnky

#### Use Case:
- **As** Igor, adding the widget for the first time
- **I want** it to say it is still reading rather than show zeros
- **so that** I never take an empty widget for an empty day

#### Acceptance Criteria:
- **Scenario:** Before any read
- **Given:** a new widget that hasn't read the Cockpit yet
- **When:** I look at it
- **Then:** it says "Today's plan, one moment" and the counts are dashes, never 0

### User Story 2069:

- **Summary:** Larry today counts the days since a workout on with the day
- **Status:** built in 6bcb0be35; host-tested (LarryTodayTests: the day count moving on); not yet on a device
- **Spec:** [Larry today](../superpowers/specs/2026-12-16-larry-today-widget-design.md)
- **Issues:** bead context-grabber-lnky

#### Use Case:
- **As** Igor, looking at the widget the morning after its last read
- **I want** the days since my workout to count on at midnight
- **so that** the figure is true today, not yesterday

#### Acceptance Criteria:
- **Scenario:** A new day
- **Given:** a reading from yesterday saying my last workout was 3 days ago
- **When:** I look at it today
- **Then:** it says 4 days

### User Story 2070:

- **Summary:** Larry today full screen on the iPhone
- **Status:** built in 4cc181f23 and 88b5598ff; added through the gallery on the iPhone 17 simulator (iOS 27.3) drawing the fake Cockpit's feed, the Inbox box under the figures and all six rows, the widget about 350 x 566 pt on the 402 x 874 screen (LarryTodayWidgetUITests); nine long rows and dark in LarryTodayPreviews, not yet rendered; not yet on a device
- **Spec:** [Larry today](../superpowers/specs/2026-12-16-larry-today-widget-design.md)
- **Issues:** bead context-grabber-qh03 (Igor, 2026-12-16, through Larry on igor2-88g.2261: the full-screen widget on iPhone)

#### Use Case:
- **As** Igor, on my iPhone's home screen
- **I want** Larry today as a full-screen widget
- **so that** the day's plan and more of the decisions waiting fill one page, not just the first few rows

#### Acceptance Criteria:
- **Scenario:** The full-screen widget
- **Given:** the Cockpit's plan has three priorities, several decisions are waiting, I weigh 185 lb against a goal of 180 and my last workout was three days ago
- **When:** I add Larry today from the iPhone's widget gallery in its tall extra large size
- **Then:** it shows "185 lb" and "3 days" at the top, an Inbox box under them saying how many decisions wait, then the three priorities numbered 1 to 3 and as many decisions under them as fit the height
- **And:** tapping the Inbox box opens Decisions, and the iPad's wide extra large still has its Inbox box beside the figures
- **What's new:** Larry today now comes full screen on the iPhone: the day's plan and the decisions waiting on one page.
