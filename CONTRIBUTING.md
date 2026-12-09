# Contributing

Thanks for wanting to help. Bug reports, sample files and small fixes are the most useful right now.

First time contributing? You are welcome here. Small steps are fine, and we will help you get to the finish.

## Reporting a bug in an importer

Open an issue with the reader or app the file came from, its version, and a few entries that fail. Please
replace the book text with your own words before you paste it: the structure matters, the text does not, and
book text is usually under copyright.

## Pull requests

1. An issue labeled `good first issue` or `help wanted` is open to anyone. Comment that you are taking it and
   start, no need to wait for approval. If you go quiet for two weeks, someone else can pick it up.
2. A new idea starts with an issue, so we agree on the approach before you write code. A typo needs no issue.
3. Add a test for the change. For an importer, a small sample written by you, never text from a real book.
4. Run these before you push:

   ```
   dart format lib test tool
   flutter analyze
   flutter test
   ```

5. Keep the app offline. A change that adds a network call, a tracking library or a new Android permission will
   not be merged.
6. Check the box in the pull request template that says you agree to [CLA.md](CLA.md). It lets the project
   also offer a commercial license. Your contribution stays available under AGPL.

## Code layout

| Path | What it is |
|---|---|
| `lib/src/importers/` | One parser per format, pure Dart, no Flutter |
| `lib/src/library.dart` | Highlights, the FSRS schedule, today's queue and the streak |
| `lib/src/backup.dart` | JSON backup and Markdown export |
| `lib/src/app_state.dart` | Saves the library after each change |
| `lib/src/ui/` | The three tabs: Review, Library and Import |
| `tool/render_test.dart` | Draws the icon and the README screenshots |
