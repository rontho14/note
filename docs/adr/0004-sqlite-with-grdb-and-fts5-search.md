---
type: decision
title: SQLite with GRDB and FTS5 search
description: Notes are stored in one SQLite database through GRDB. Search uses SQLite's FTS5 index, with typo tolerance built on the index's word list.
tags: [storage, database, search, sqlite]
generated:
  by: claude-fable-5-2
  at: 2026-11-10
status: stable
decision_status: accepted
sources:
  - docs/VISION.md
  - docs/adr/0001-local-only-app-with-no-backend.md
---

# 0004. SQLite with GRDB and FTS5 search

## Context and Problem

With everything on the phone ([ADR 0001](0001-local-only-app-with-no-backend.md)), the app needs a local store for notes, drawers, the trash and formatting corrections. It also needs search that updates on every keystroke, matches partial words, ignores accents and tolerates typos.

## Considered Options

**Storage**

- **Plain text files, one per note.** Easy to export, but titles, drawers and corrections need a second store, and search needs an index anyway.
- **SwiftData or Core Data.** Apple's own frameworks. They hide the SQL, give no direct access to FTS5, and make schema migrations harder to test.
- **SQLite through GRDB.** Direct SQL, explicit migrations, and full access to FTS5. GRDB is a widely used Swift library for SQLite.

**Search**

- **Scan every note on each keystroke.** Simple, but it slows down as notes accumulate and gives no ranking.
- **A separate search library.** Another dependency and a second copy of the data to keep in step.
- **SQLite FTS5.** A full-text index inside the same database, updated in the same transaction as the note.

## Decision

The app stores all data in one SQLite database, accessed through GRDB. Search uses an FTS5 index over note titles and text.

- Partial words match through prefix queries.
- Accents are ignored through the index's tokenizer settings.
- Typo tolerance is a second pass. When a search word finds little or nothing, the app compares it with the index's word list, finds the closest real words by edit distance, and searches again. Very short words get no correction, medium words allow one wrong letter, and long words allow two.
- Exact and partial matches always rank above typo-corrected ones.

### Settled details

Settled on 2026-12-12, when the index was built.

- **The index is an external-content FTS5 table, `noteSearch`, over `note`'s `title` and `text`.** GRDB's `synchronize(withTable:)` writes the triggers that keep it in step, and they run inside the statement that writes the note, so the note and its entry change in one transaction. The index holds no second copy of the text. A table with its own copy, keyed by note id, was weighed and declined: FTS5 can't index a column it doesn't search, so every save would scan the index to find the old entry.
- **Entries are keyed by `note`'s implicit rowid.** `note` has a blob primary key and no `INTEGER PRIMARY KEY`, and SQLite's `VACUUM` may renumber such a rowid. The app never runs `VACUUM`. Code that ever adds one must rebuild the index in the same change, with FTS5's `rebuild` command.
- **The tokenizer is `unicode61` with `remove_diacritics=2`**, so case and Latin accents don't count.
- **Notes in the trash stay indexed.** Search leaves them out when it reads, so restoring a note needs no reindex.
- **The index's tokenizer alone decides what matches.** `SQLiteNoteStorage.search(_:)` splits and folds what is typed with the same tokenizer, through GRDB's `makeTokenizer(_:)`, then quotes each word, with a prefix star, into a pattern it binds as an argument, so typed syntax such as `AND`, `NEAR(`, `*` or quotes never reaches FTS5. What is typed may hold no word at all, such as `*` or `,`, and the store says so with `SearchOutcome.noWords` rather than an empty list, so nothing outside the store splits words a second way. The store builds the `SearchResults` itself, matched lines included, so that work stays off the main actor. GRDB's `FTS5Pattern(matchingAllPrefixesIn:)` was weighed and declined: it splits with FTS5's `ascii` tokenizer, which keeps punctuation outside ASCII, such as `—`, inside a word, so a second splitter would decide what a word is. Every way to build an `FTS5Pattern` also checks it in a new in-memory database, on every keystroke.
- **Every word of a query matches as a prefix, and every word has to match**, in the title or the text, in any order. Typing more narrows the list.
- **A search returns at most `SearchResults.limit` notes**, the newest that match. It reads `SearchResults.readLimit`, one past the limit, and `SearchResults` makes the cut, so it knows whether the limit cut them, and the list says so. The limit bounds the list and the text read for it. SQLite still goes through every match to sort them by date, as [PERFORMANCE.md](../PERFORMANCE.md#not-true-yet) lists.
- **`MatchedLine` in `NoteCore` finds the line a result shows**, folding each letter by lowercasing it and taking off its combining marks. That agrees with the tokenizer across Latin script but for a few letters, such as `µ`, which the tokenizer makes `μ`, and `ſ`, and it differs for Greek accents and Cyrillic `й`. A note matched on such a letter shows its first line untinted. `SearchSampleTests` checks that every note the matching set finds shows its match. Foundation's `folding(options:)` was weighed and declined: it turns `ß` into `ss` and `ﬁ` into `fi`, which the tokenizer keeps. FTS5's own match positions, through `highlight()`, were declined too: they need markers that byte-exact text can hold, and they move the line out of `NoteCore`'s tests.
- **A word is corrected only when, alone as a prefix, it matches no note outside the trash.** The decision's "little or nothing" is narrowed to nothing: "little" would need a count to tune, and correcting a word that does match fills the list with near words, such as `from` for `form`. A word that only a trashed note holds is corrected too, since the trash isn't searched. Every word of a query has to match, so a search that corrects a word finds nothing as typed: close matches never sit beside notes found as typed, and show alone under `close match`. `SearchResults.match` says which. A search that finds no note either way gives `SearchOutcome.noMatch`, so `SearchResults` always holds a note found.
- **The close-match pass decides its misspelled words before it reads the word list, and reads the notes once.** It runs only when the words as typed find nothing. A query of one word has that word misspelled, since it just found nothing alone, so it isn't searched a second time. In a longer query, each word that matches no note outside the trash alone is misspelled, and the others stay as typed. Each misspelled word becomes its close words, and one read finds the notes that hold every term. No misspelled word, or a misspelled word with no close word, gives `SearchOutcome.noMatch`.
- **A search's words are `SearchTerm` values in `NoteCore`**: a word as typed matches as a prefix, and a misspelled word's close words each match as a whole word. `MatchedLine` tints each term the way the index matched it, so a close word such as `milk` never tints `milkshake`. `SearchResults.match` follows from the terms, and only `NoteStore` writes them in FTS5's syntax.
- **An edit is a letter added, removed or changed, or two neighbors swapped**, Damerau's distance restricted, because a swap is one of the most common typos on a phone keyboard. `TypoTolerance.correction(for:)` says whether a word can be corrected and within how many edits, as `TypoTolerance.noCorrectionLength` and `TypoTolerance.oneEditLength` set, and the typo set `SearchSampleTests` runs tunes them. A word is compared whole, so a half-typed misspelling waits until more of it is typed. Lengths and edits count Unicode scalars, as SQLite's `length()` does, so the store's length filter and the distance agree on a word that keeps a combining mark.
- **A misspelled word becomes at most `TypoTolerance.closeWordLimit` close words**, the closest first, any of which may match, each as a whole word.
- **The close words come from `noteSearchWords`**, the `fts5vocab` table `v5` creates over the index, which lists each indexed word once. The store reads only the words of a length `MisspelledWord.closeLengths` allows, and none for a word that gets no correction, and measures the distance in Swift on that short list: SQLite has no edit distance built in, and its `spellfix1` extension isn't in the system's SQLite. `TimedOperation.searchQuery` times both passes together.
- **`NoteInvariants` checks the index after the UI tests**, through `NoteDatabase.invariantViolations(inDatabaseAt:)`. It compares each note's rowid with `noteSearch_docsize`, the index's own record of its entries, on a read-only connection. FTS5's `integrity-check` was weighed and declined: it is an `INSERT`, so it can't run read-only, and it reports a gap as corruption without naming the note. Reading the index's rowids was declined too, because an external-content table returns the notes' own rowids.

## Consequences

- Notes and their search index change together in one transaction, so the index cannot fall out of step.
- GRDB is the app's one significant third-party dependency. Only the storage module may import it.
- Schema changes are explicit migrations, and each one gets a test.
- Search speed has a goal in [PERFORMANCE.md](../PERFORMANCE.md), which becomes a budget that fails the build once the first version is complete.
- The edit-distance thresholds decide how forgiving search feels. They need a test set of real typos.
- The database is not encrypted by the app. It relies on iOS file protection, whose default class keeps app data encrypted from a restart until the first unlock. [SECURITY.md](../SECURITY.md) says what that leaves open.
