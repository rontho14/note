# Performance

How fast the app has to be, at what size, and what it does when something breaks. [VISION.md](VISION.md) says what the app does.

The goal is an app much better than Apple Notes, and better and faster than the note apps most people use. Speed is most of what makes a notes app feel good: the thought is there now, and it won't wait for a spinner.

**Every number here is a goal. None has been measured on a phone.**

## Principles

1. **Typing comes first.** Saving, searching, formatting and list updates all wait for the keyboard. A letter never waits for them.
2. **Work follows what is on screen, not what is stored.** A screen that shows twelve rows does the work of twelve rows, whether there are fifty notes or fifty thousand. A keystroke in a long note costs what it costs in a short one. Before adding a query or a loop, ask what it does at the sizes below.
3. **The main thread draws and nothing else.** No database read, no scan of a whole note, no file work. A result that is late for a frame arrives in a later one.
4. **No spinners.** While new content is on its way, keep showing what was there: the last results, or the note as plain text. Never flash an empty screen at someone who has notes.
5. **Get ready early.** The page for view mode is built when the finger starts to move, so it is there when the flick lands. Use the time a gesture takes.
6. **Safe before fast.** A shortcut that can lose or change text is a bug, however fast it is. The rules under [When something fails](#when-something-fails) win over every number here.
7. **Simple until measured.** Code that costs what principle 2 allows stays plain. A cache, a second index or a move to UIKit needs a measurement that shows the plain version missing a goal.

## Sizes

| Size | Notes | One note | What has to hold |
|---|---|---|---|
| Large | 10,000 | 100,000 characters, about 60 pages | Every goal below |
| Extreme | 100,000 | 1,000,000 characters, longer than most novels | Nothing is lost, nothing crashes, and the app never freezes for more than 250 ms. If SwiftUI's text editor can't do that, this is the measurement that moves write to UIKit |

Few people will reach the large size. It is the design size because an app that is fast there is fast for everyone, and still fast after ten years of notes. Large sizes come together: 10,000 notes, with some long ones among them.

## Goals

They hold at the large size, on the slowest iPhone that runs the oldest iOS the app supports, for 95 of 100 tries.

| What the person does | Goal |
|---|---|
| Opens the app from cold | First frame within 400 ms of the tap, keyboard up within 600 ms |
| Types a letter | Under 5 ms of main-thread work, so the letter is in the next frame |
| Types in the search field | Results within 50 ms of the keystroke, or 100 ms when a typo has to be corrected |
| Flicks to view mode | The formatted page is there when the flick lands |
| Opens a note from the list | The note is on screen within 100 ms |
| Saves | The note is stored within 50 ms, and the swipe never waits for it |
| Scrolls or swipes between screens | No dropped frames |

The 400 ms, 100 ms and 5 ms figures are Apple's guidance for [launch](https://developer.apple.com/videos/play/wwdc2019/423/) and [responsiveness](https://developer.apple.com/documentation/xcode/improving-app-responsiveness). The rest are my choices, based on [the observability research](research/observability.md), and the first real measurements may move them. Moving one is a change to this file with the measurement as its reason.

Launch has to stay flat as notes pile up. So the keyboard waits for one thing, the note a launch may reopen. The first launch after an update that changes the database is the exception: it may take longer, and it says so on screen.

## When something fails

Phones run out of space and batteries die mid-sentence. This is the target. [ADR 0005](adr/0005-app-structure-and-enforced-boundaries.md#settled-details) says how the app shows a failure. In order of importance:

1. **A stored note is never damaged.** Every change is one transaction, so it happens completely or not at all. A migration that fails leaves the notes as they were.
2. **A crash costs seconds of typing, never a note.** `Autosave.longestDelay` sets how many seconds. Leaving the app or the screen stores at once, though iOS can still kill the app before that finishes.
3. **When the app can't store, it says so.** The text stays on screen, where the person can copy it out. The app never pretends that a save worked.
4. **When the database won't open, the app leaves it alone.** It never deletes it, replaces it or starts an empty one over it. The person can still get the file out.
5. **What can be rebuilt never blocks what can't.** The search index changes in the same transaction as the note, so a broken index stops saves too. The notes hold everything needed to rebuild it, so the app rebuilds it and tries the save again.
6. **Slow never becomes stuck.** Work that grows with the number of notes, such as a migration, an import or an export, runs off the main thread and shows that it is running. iOS kills an app that takes too long to launch, and a person can't get past that.

## Not true yet

I found these by reading the code on 2026-12-24, not by measuring. Each is work that grows when it shouldn't, or a failure handled worse than above. Delete the line when it is fixed.

Speed:

- **The notes list reads every note.** `SQLiteNoteStorage.noteSummaries` fetches a row for each note, and does it again after every change, autosaves included. SQLite loads a note's whole text to cut its first words. It runs while the person is typing, off the main thread, and then hands the whole list over.
- **A keystroke hands view the whole note.** Until the page is built, view draws the text plain, and it does that beside the write screen while the person types. For a long note that may be the most expensive thing on the main thread.
- **A keystroke scans the note on the main thread.** SwiftUI compares the old text with the new one to restart autosave, and each autosave compares the text again and counts to the caret.
- **Deleting a drawer reindexes its notes.** The search index's update trigger from `v4` runs on any change to a note, so moving a note to the trash, to another drawer or out of a deleted one indexes its whole text again. On a Linux server on 2026-12-25, deleting a drawer of 5,000 notes took 0.7 s, and 0.05 s with a trigger that runs only when the title or text changes. Other changes wait in the queue behind it.
- **Search reads every match, not only the ones it shows.** `SearchResults.readLimit` cuts the list after SQLite has sorted all the matches with their full text. Finding the ids first and then reading the text of those would fix it.
- **Correcting a typo walks the whole word list.** The store asks only for words of a close length, but SQLite looks at every word to find them.
- **Every screen loads at launch.** The full list, the trash, the drawers with their counts, and the purge all start with the app. The purge shares a queue with the note the keyboard waits for.
- **Opening a saved note waits for its page.** The app builds the whole formatted page before it moves to view, where principle 4 would show plain text first.
- **The first letter of a search blanks the list** until the results arrive, which breaks principle 4.
- **A page's cost is its links times its lines.** `Page` goes through every detected item for every line.
- **Updates run before the first frame.** `NoteApp` opens the database on the main thread. A pending migration first copies the whole file there, then runs there.

Failure:

- **A broken search index stops saves.** The person sees that a save failed and keeps the text on screen, but the app doesn't rebuild the index and try again.
- **One damaged note hides the whole list.** The list reads all its rows or none, so a row that can't be read leaves the screen empty under a notice.
- **A full phone keeps the person on write.** Text that can't be stored stays on screen, and until it is stored no other note opens.
- **A dead battery can undo the latest saves.** GRDB's database pool uses SQLite's `synchronous = NORMAL`, which survives an app crash but can roll back the changes since its last sync when the phone itself goes down. The database stays intact.

## Measuring

Measuring waits until the app is mostly done. The five steps of the build order come first, then the budgets.

Today `LaunchMeasurement` and `TimedOperation` write durations to the log, and `NotesScrollTests` records how a long list scrolls. None of them has a limit, so a slow change fails nothing. `LaunchMeasurement` also starts when the app's own code does, which is later than the tap the goal counts from.

When the time comes:

- Goals become budgets that fail the build. In the Simulator they catch a change that made things slower. Only a real phone says whether a goal is met.
- Report the median and the 95th percentile, with the phone, the iOS version and the number of notes beside them.
- A number that has no recorded run behind it doesn't get published.

### Against other apps

The plan is a technical post that compares the app with Apple Notes and the most used alternatives. For it to be worth reading:

- Same phone, same iOS, same notes loaded into each app, same actions, all with sync settled.
- Time every app from outside, with a camera or a screen recording, this one included. Our own log can't be compared with an app that has none.
- Test at several sizes, up to the large one, because small libraries make every app look fast.
- Publish the method, the notes and the raw numbers, so anyone can repeat it.
- Print the tests this app loses.
