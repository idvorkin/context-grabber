# Previews first: a view's preview before the simulator

Igor, 2026-12-14: "let's use previews whenever we can", the "do it" on a three-part plan. Beads
context-grabber-iugn (the ladder's rung), context-grabber-ladz (a changed view must have a preview) and
context-grabber-l4ly (previews of the main screens and a gallery). Stories 1967-1971.

## Why
- The simulator rung builds the app, boots a simulator and runs UI tests: minutes, for a change that may only move a
  padding or a colour. A SwiftUI preview of the view shows that change in seconds once the app has built for previews,
  with no simulator of the lane's own.
- The ios-codev practice is previews first and the simulator second, for what a preview can't show: going from screen
  to screen, gestures, system services, anything over time.

## Goals
- The ladder renders every changed view's previews to pictures, on a rung of its own before the simulator, and says
  where the pictures are.
- A change made only of views whose previews show it skips the simulator.
- The simulator still runs for anything a still picture can't show, and the ladder says which file sent it there and
  why.
- The ladder's `--all` and `--full` behave as before.

## Non-goals
- Judging the pictures: the ladder makes them and names the folder; a person or an agent looks.
- Replacing any UI test class. A class still runs whenever the simulator does.
- iPhone previews: the pictures are on the iPad while the no-iPhone rule for whiteboard work stands.

## Where a view's previews live
- In the view's own file, or in a file beside it named after it with `+Preview` (the repo's split-files rule).
- A dedicated preview source still present in the checkout (a `+Preview` sibling or a Swift file in the app's
  previews folder) is eligible for preview coverage without a comparison to the base.
- A change to the shared preview fixtures renders every preview in the previews folder.

## The previews rung (story 1967)
- Between the Mac rung and the simulator rung. It runs when the change has at least one view with a preview, and is
  skipped, said so, when none has.
- Each changed view's previews are rendered to a PNG, one per preview, in the run's log folder under `previews/<run id>/`.
  The ladder prints each picture's time and, at the end, the folder.
- It takes a build lane, as the simulator does: rendering builds the app for Xcode's preview simulator.
- A preview that doesn't render stops the climb, naming the view and the preview's number. If Xcode's preview service
  times out or the bridge closes before answering, the rung is unavailable. The
  [test ladder guide](../../TESTING.md#climbing-just-test-ladder) gives the exit code and how to climb without previews.
- A changed view with no preview is not a failure here: the ladder says it has none and the simulator runs for it.
- If the ladder cannot plan the preview run, it stops and reports the error.

## When the simulator is skipped (story 1968)
- The ladder looks for a call that constructs each affected view in a preview and checks the changed lines for
  markers of behavior a still picture can't show. A call to a view's static helper alone gives it no coverage, and
  neither does a view the preview builds only after an interaction, even through several builders that supply the
  destination or content. This includes links, navigation destinations, sheets, full-screen covers, popovers,
  menus, context menus, alerts, confirmation dialogs and inspectors. A link or menu's visible label still counts
  (bead context-grabber-h0vg).
  - going between screens: navigation, a sheet, a popover, an alert, a dialog, a link opened, dismissing
  - a gesture or a control: taps, long presses, drags, drops, a context menu, swipe actions, keys, focus, a button, a
    toggle, a picker, a search field, a disabled control, whether or where a tap lands, a button's style, a drag or a
    drop target, an action, pull to refresh
  - a system service: Health, location, audio, the app's shared model, a launch hook, widgets, Live Activities,
    notifications, iCloud, PaperKit, the pasteboard, speech
  - something over time: what runs when the view appears or changes, a timer, an animation, a transition
  - what a UI test reads: an accessibility identifier, label or value
- A changed line counts with the lines that open the blocks around it: a statement inside a button's action, or in what
  runs when the view appears, is that button or that appearance changing.
- A change outside every view's body (a helper or a model kept in the view's file) needs the simulator.
- The ladder compares against where the branch left main, masking comments and checking the original surroundings of
  removed lines.
  A new file, a path given with `--changed`, or a file it cannot compare is read whole and needs the simulator unless
  it is a dedicated preview file.
- Known limit: a changed piece of text a UI test finds by its words looks like a look-only change. The previews show the
  new words; the UI test that looks for the old ones runs the next time the simulator does.
- When every changed file that the app builds is such a view (or a preview file), the simulator rung is skipped, saying
  the previews showed every view that changed. The Mac rung still builds.
- Any other app file in the change or a file that drives PaperKit runs the simulator as before. A file the previews
  show adds no UI test class and no smoke section of its own. With `--all`, `--full`, or `--rung 2`, previews never
  suppress simulator coverage. As before, `--all` runs every class, while `--full` and `--rung 2` use the map and can
  skip a change that touches nothing the simulator builds.

## A changed view has its previews (story 1969)
- `just test`, which the gate runs, fails when a SwiftUI view file the branch changes under the app has no `#Preview`
  where the rule above looks (its own file or its `+Preview` sibling), naming the file and how to fix it. It runs for
  any change to the app's code.
- Only changed views are held to it, including SwiftUI wrappers around UIKit views and controllers. A view nobody
  touches keeps working without a preview. There is no backlog list.
- Previews and fixtures must be Debug-only. A preview counts when its branch can run in Debug and is unavailable in
  Release. An earlier branch that always runs in Debug makes later alternatives ineligible. Fixture data replaces the
  network and the app's whole model, which starts Health, location and the Cockpit. The only allowed web addresses
  have a hostname ending in `.invalid` and an in-app stand-in. These preview checks also apply in changed app files
  without a view declaration. The whole-model check includes explicit construction in the preview and its Debug-only
  fixture code, including expressions evaluated inside strings. It cannot detect an initializer whose type is inferred.
- Each view that can show the app's copyable error needs a preview of that view whose name says it shows an error
  (error, problem, broken, fail, offline, outage, no Cockpit).
- A file that isn't really a view, or a view that can't be previewed, goes on a reviewed list with the reason, as the
  simulator-needs list does. A missing list, a listed file that is gone, or a listing with no reason fails. When the
  branch has no comparison to main, the check says there is no change to compare.

## Previews of the main screens (story 1970)
- A UI reviewer can see, as pictures on fixture data: Home's launchers, Today's health cards, Places' day cards, the chat
  list and a thread, the card's deal and its stack drill, the Gym Timer's modes, Breathe's setup and ring styles,
  Settings' rows, and the board's problem row.
- Where a screen needs the app's whole model, its preview shows the parts that fill it, as the screen lays them out.
- Each screen that can show an error has a preview showing it on purpose, named so.
- Previews never reach the network, Health, location or iCloud; they are in Debug builds only.
- Not covered: the board itself, its menus and its note (a live board model and PaperKit).

## The preview gallery (story 1971)
- One command renders every preview in the app to a folder, with a page showing every picture with its name and a
  contact sheet, and prints the folder.
- It takes one build lane for the whole run. A preview that doesn't render is listed with its error; the rest still
  render, and the run fails at the end.
- A filter limits it to the preview files whose path matches.
- Each picture is the preview it is named for, never a copy of another preview of the same file; a named preview whose
  picture can't be confirmed fails, naming what came back.

## Acceptance criteria
- A branch that changes one padding in a view with two previews renders both, prints the folder, builds for the Mac and
  skips the simulator.
- The same view with a changed button, gesture, accessibility identifier or animation renders its previews and still
  runs the simulator, naming the line that sent it.
- A view with no preview runs the simulator as before, the ladder saying it has none.
- A preview that won't render stops the climb on the previews rung.
- `--all`, `--full` and `--rung 2` keep the simulator selection that the same change had before previews were added.
- The ladder's dry run prints the previews it would render and the files they cover.
- A branch that changes a view with no preview fails `just test`, naming the file; adding a Debug-only preview, or a
  reviewed listing with its reason, passes.
- A preview outside `#if DEBUG`, one that reaches a real web address or makes the whole app model, fails; so does a view
  that shows the copyable error with no error-state preview.

- `just preview-gallery` renders every preview to a folder with its page and contact sheet; a broken preview is listed with its error and fails the run.
