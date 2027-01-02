---
type: decision
title: Formatting from text shape, without AI
description: View mode works out headings, lists and paragraphs from the shape of the text using fixed rules. No model is involved, and the user corrects wrong guesses.
tags: [formatting, view-mode, ai, product]
generated:
  by: claude-fable-5-2
  at: 2026-11-10
status: stable
decision_status: accepted
sources:
  - docs/VISION.md
  - docs/adr/0001-local-only-app-with-no-backend.md
---

# 0002. Formatting from text shape, without AI

## Context and Problem

Notes should look organized in view mode, with headings and lists, but the owner does not want to type Markdown symbols. The first plan had a server-side model rewrite each note into Markdown. With no backend ([ADR 0001](0001-local-only-app-with-no-backend.md)) and a buy-once price, that is no longer possible.

## Considered Options

- **Server-side AI rewrite.** Needs a server and a paid model for every note, which a one-time price can't fund.
- **A small model on the phone.** Research on 2026-11-09 found that 1B to 3B models run on iPhones, but found no evidence that they reformat a note without dropping or changing words. Apple's built-in model is not available on the owner's iPhone 14 Pro Max. A bundled model adds a download of about 700 MB and a few gigabytes of memory use.
- **Markdown typed by the user.** Predictable and well understood, but it makes the user type symbols, which the owner rejects.
- **Fixed rules that read the shape of the text.** A short line standing alone is a heading. A line ending in a colon labels what follows. Several short lines in a row are a list. Longer lines are a paragraph. No symbols and no model.

## Decision

View mode formats a note with fixed rules that read the shape of the text. No model is used anywhere in the app.

- When a rule is unsure, the line is shown as plain text.
- The user corrects a wrong guess by holding the line and choosing heading, list item, checkbox or plain text. The app remembers the correction.
- Dates, links, phone numbers and addresses are recognized with the detector built into iOS.
- The target is at least 90% of lines guessed correctly on real notes.

### Settled details

- `ShapeRules` in `NoteCore` owns the rules and their numbers, `ShapeRules.shortLength`, `ShapeRules.listLength` and `ShapeRules.headingWords`, and lists the rules in the order they claim a line: each line takes the first rule that claims it. It is a pure function of the text, tested on the Mac.
- A list without a label needs at least `ShapeRules.listLength` short lines, because two short lines are as likely to be one sentence broken in two.
- A heading is a short line with a heading's shape that opens a block and has a paragraph line or a label under it, or that is a block of its own with another block after it. The written samples showed that people put a heading directly on top of its paragraph far more often than alone. A heading directly on top of a list with no colon still reads as a list item: the two shapes look the same, and when unsure the rules don't guess a heading.
- `ShapedLine` keeps each line's range and its break's range, and every line, blank ones included. The lines and their breaks give back the text byte for byte, so view drops nothing. `Page` turns them into the rows view draws: a case for each kind of written line and one `gap` for a run of blank lines, so view never meets a blank line it would have to draw. A gap under a heading is left out, because the heading's own space stands in for it.
- `DetectedItem` in `NoteCore` finds links, phone numbers, addresses and dates with `NSDataDetector`, once over the whole note, so an address over two lines is one item, and builds the URL that opens each in the app that handles it. `Page` cuts each item to its part on each line as `Page.Part`'s own item case, and both parts of a two-line address open the same place. A `DetectedItem` is always a whole item as the detector found it; holding a line's part of it in a `DetectedItem` was weighed and declined, since review asked for each in turn. Calendar opens through a URL scheme Apple doesn't document, so it was checked by hand on the Simulator of each iOS version the app supports, on 2026-11-30, where it opened Calendar on the right day. The detector reads relative dates such as `tomorrow` against today and takes no reference date, so a date is kept only when it names its day of the month in figures; a time such as `3pm` or a count such as `2 weeks` doesn't count. `DetectedItem.items(in:)` applies that rule before any URL is built, so building a URL only ever fails for want of a URL; folding the rule into the URL switch was weighed and declined, since review asked for each in turn. The words that make a number a time or a count are English, so in another language a count can still read as a day. A link is kept only when it is a web, mail or phone address, because iOS also detects addresses such as `sms:` that start another app with what the text says. An item whose URL can't be built is left out, so nothing is underlined that a tap can't open.
- Until real notes exist, the rules are measured on written sample notes in `NoteCoreTests/SampleNotes`, tagged line by line with the kind a reader would give them. `SampleNotesTests` owns the set's minimum size and the floors: overall accuracy, and a precision floor for headings, labels and list items, highest for headings because a wrong heading costs more than a missed one. The samples were written before the rules and are not retagged to make a rule pass. The same agent wrote both, so the real-notes target above still stands.

## Consequences

- Formatting is instant, works offline and costs nothing to run.
- The same text always produces the same result, so the rules can be tested with a large set of real notes.
- The rules will guess wrong sometimes. The correction gesture and the 90% target exist because of that.
- A correction has to stay attached to its line while the text is edited. That tracking is the hardest part of the feature and needs thorough tests.
- The rules are tuned for short notes, and long prose may format poorly.
- The app cannot tidy a messy note or suggest a title. A model on the phone can be reconsidered later, once tests on a real phone show it keeps every word.
