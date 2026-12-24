# Security

What the app protects, who it protects it from, and the rules that follow for every feature. [VISION.md](VISION.md) says what the app does, and the [ADRs](adr/index.md) hold the decisions.

People write things in a notes app that they tell nobody. The app makes them one promise: **a note leaves the phone only when its owner sends it out or their iPhone backs it up.** With no server and no account, there is no password to leak and no database of everyone's notes to break into. What is left to defend is one person's phone, the copies of their notes, and our own code.

Losing a note is a failure too. [PERFORMANCE.md](PERFORMANCE.md#when-something-fails) covers that.

## Where notes are

What we protect is note text, titles, drawer names and search queries. Dates, counts and lengths say much less, and they may be logged. This table lists every place the content can sit. A feature that adds a place adds a row in the same commit.

| Place | What it holds | What protects it |
|---|---|---|
| The database and its write-ahead log, at `NoteDatabase.defaultLocation` | Everything, and the search index with its list of every word | The app's sandbox and iOS file protection |
| The copy `PreMigrationCopy` makes before a migration | Everything, as it was at that update | The same |
| Device backups | The database and the copy | iCloud: Apple holds the key, unless Advanced Data Protection is on. A computer: a password, if the person chose encrypted backups |
| The picture iOS takes for the app switcher | Whatever was on screen | iOS |
| The clipboard | What the person copied | Nothing. Other apps can ask to read it, and Universal Clipboard can carry it to the person's other devices |
| Apple's Writing Tools, when the person uses them on a note | The text they selected | Apple Intelligence works on the phone or on Apple's servers, under Apple's privacy terms |
| Another app the person opened from a note | The link, number, date or address they tapped | That app |
| Exported files, once export exists | The notes the person picked | Nothing from us. They are plain files wherever the person put them |

Logs and crash reports aren't in the table because no note may ever reach them.

## Threats

| Who | What they could do | What stops them | What we accept |
|---|---|---|---|
| Someone holding the unlocked phone | Open the app and read | The iPhone's own Face ID lock, if the person turns it on | Without that lock, they read everything |
| A thief with the locked phone | Pull the files off it | iOS encrypts them with a key that needs the passcode | After the first unlock since a restart, the key stays in memory, so forensic tools that break into iOS can reach the notes. [ADR 0005](adr/0005-app-structure-and-enforced-boundaries.md#security) says why the app doesn't use the strictest class |
| Someone who gets a backup | Read the database inside it | The backup's own encryption | An unencrypted computer backup is readable by whoever has the computer |
| Another app on the phone | Read the notes, or send the app something harmful | The sandbox. The app has no URL scheme, no extension and no shared container, so nothing can call into it | |
| Whoever wrote text the person pastes or imports | Hide a link, inject SQL, or crash the app with odd text | The app never runs text. A link opens only on a tap, and view shows the characters as typed. SQL and search values are bound | A lookalike web address can still fool a person |
| The maker of a keyboard the person installed | With Full Access on, send every keystroke to a server | iOS asks the person before granting Full Access | The app doesn't block other keyboards. That choice belongs to the person |
| Our own supply chain: a dependency, a build tool, an agent's commit | Add code that reads notes and sends them out | One dependency, pinned to an exact version. No network code. Import checks. Review | This is the likeliest way the promise breaks, because it needs no access to the phone. The author's Mac builds the app, so its tools count too |

Three things are out of scope. An iPhone that is already compromised can read anything the app can. Someone who knows the passcode is the owner as far as the app can tell. And the app can't control what Apple does with a backup it holds the key to.

## Rules

1. **No code that makes a network request.** That includes the indirect ways: a web view, a remote image, a link preview, a geocoder, a file read from a web address. A link is handed to iOS, and only on a tap. Changing this takes a new ADR that replaces [ADR 0001](adr/0001-local-only-app-with-no-backend.md).
2. **Content goes out only on an action whose purpose is to send it.** Tapping an address sends that address to Maps, and exporting writes the notes that were picked. Nothing is sent early, in the background, or along with something else. Spotlight, widgets and Siri would each put content outside the app, so each needs its own decision.
3. **Text from outside is data.** Pasted text, imported files and theme files may be huge, broken or hostile. Bind every value in SQL, and quote every word given to the search index. An import checks a file before it stores anything, stores all of it or none of it, and uses no path or name from inside the file to decide where to write. A theme file can set colors, fonts and a background, and can't name a web address.
4. **No content in a log or a crash message.** `NoteTelemetry` takes no free-form text. An error that stops the app is reported as a code, never as the error's own description, because a library decides what goes into that.
5. **Deleted means gone.** Until the 30 days are up, a deleted note can come back. An erased draft was never saved and skips the trash. Once the app has purged a note, which it does when it is next opened, no file it keeps may hold the text: not the search index, not free space in the database, not the write-ahead log, not an old copy. Backups made earlier are out of our reach.
6. **Files with content stay in the database's folder.** Not in `tmp`, not in `Library/Caches`, not in user defaults. A file that has to be made for an export goes as soon as the export ends.
7. **Ask iOS for nothing.** The app needs no permission today. Not contacts, location, photos or notifications. A feature that needs one says why in an ADR and still works when the person refuses.
8. **Use the iPhone's security, never our own.** No homemade encryption, PIN or lock screen.
9. **A dependency gets full access to every note.** That is what adding one means, so it takes an ADR. Pin it to an exact version and read what changed before moving the pin.
10. **No real note goes in the repository.** It is public, and its history is permanent. Tests and sample notes use invented text. When real notes measure the formatter or search, they stay on the author's Mac and only the scores are committed.

## Not true yet

I found these by reading the code on 2026-12-24. Each one breaks a rule above. Delete the line when it is fixed.

- **A note can end up in a crash message (rule 4).** `stoppingTheAppOnFailure` prints the error's description. When GRDB can't decode a stored row, that description holds the whole row, text included. It takes a damaged date or id, so it is rare, but the fix is small: report a code, as opening the database already does.
- **A purged note leaves traces (rule 5).** SQLite normally leaves deleted text in the file until something overwrites it, and the search index keeps old entries until it merges them. The app sets neither SQLite's `secure_delete` nor the index's `secure-delete`. Setting both isn't enough, because the write-ahead log keeps old text until it is truncated. I haven't checked what Apple's build of SQLite does by default.
- **The copy from before a migration outlives the trash (rule 5).** It stays until the next migration replaces it, so it can hold a note purged months ago.
- **Only review enforces rule 1.** [ADR 0005](adr/0005-app-structure-and-enforced-boundaries.md#checks) lists a check for networking code as a candidate. The app's main promise deserves one.
- **A link can start another app.** `DetectedItem` keeps whatever address iOS detects, so a tap may open something other than a web page. View should open only the kinds of link it means to, from a list.
- **Search may write notes to temporary files (rule 6).** SQLite sorts every match with its text, and a sort too big for memory can spill to disk. I haven't checked whether it does on an iPhone. The fix for [slow search](PERFORMANCE.md#not-true-yet) removes the question.
- **Nobody has decided about Writing Tools.** The write screen offers whatever iOS puts there. It acts only when the person asks, but it can send text to Apple, and the vision says no AI.
- **CI installs whatever is newest.** The workflow uses its checkout action by a tag that can move, takes XcodeGen and Periphery at their latest versions, and doesn't limit its own token. The Mac that builds the app gets both tools from Homebrew the same way. Pin them before the app is sold.

## Sources

Read on 2026-12-24:

- Apple on [file protection classes](https://support.apple.com/guide/security/data-protection-classes-secb010e978a/web), [locked apps](https://support.apple.com/guide/personal-safety/lock-or-hide-apps-on-your-iphone-ipsd0be4c185/web) and [keyboards with Full Access](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard).
- Apple on [Apple Intelligence and privacy](https://www.apple.com/legal/privacy/data/en/intelligence-engine/) and [Universal Clipboard](https://support.apple.com/en-us/102430), from search results only.
- SQLite on [`secure_delete`](https://www.sqlite.org/pragma.html#pragma_secure_delete) and the search index's [`secure-delete`](https://sqlite.org/fts5.html).
