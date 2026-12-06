<p align="center"><img src="assets/icon/icon-256.png" width="96" alt="Subraya icon"></p>

# Subraya

Review your book highlights a few minutes a day. Free, offline, and nothing leaves your device.

<p align="center">
  <img src="assets/screenshots/review-light.png" width="250" alt="Today's review: one highlight on a card with Again, Keep, Less often and Discard buttons">
  <img src="assets/screenshots/import.png" width="250" alt="Import screen with Kindle, KOReader, Markdown and CSV">
  <img src="assets/screenshots/review-dark.png" width="250" alt="The same review card in dark mode">
</p>

You highlight a book, and a month later you barely remember what you marked. The highlights stay locked in the
reader or in a file nobody opens. Subraya brings a few of them back every day, spaced so you see each one right
before you would forget it.

## What it does

1. Imports your highlights from Kindle (`My Clippings.txt`), KOReader (the JSON from its exporter), Markdown and
   CSV files.
2. Shows 5 to 15 of them a day (you choose), mixing ones that are due with new ones, and at most 3 from the same
   book when your library has enough books.
3. Schedules the next review with [FSRS](https://github.com/open-spaced-repetition/dart-fsrs), the same
   spaced repetition algorithm modern Anki uses.
4. Keeps a streak. No points, no leagues.
5. Lets you search, delete and export everything as JSON or Markdown, whenever you want.

A highlight is not a question with a right answer, so the buttons say how often you want to see it:

| Button | What happens | FSRS rating |
|---|---|---|
| Again | Comes back soon | Again |
| Keep | Normal spacing | Good |
| Less often | Longer spacing | Easy |
| Discard | Leaves the review, stays in your library | none |

## Privacy

1. No account, no server, no analytics, no crash reports.
2. The Android app does not ask for the internet permission. You can check it in
   [`AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml), and the release build checks the APK too.
3. Your library is one JSON file in the app's private folder. Android's automatic Google backup and device
   transfer are turned off for it, so the only copies are the ones you export from the Import tab.

## Install

Download from the [latest release](https://github.com/Dio77799/subraya/releases/latest):

| Platform | File |
|---|---|
| Android | `subraya-android-arm64.apk` for most phones made since 2017, `subraya-android-arm32.apk` for older ones, `subraya-android-x64.apk` for Chromebooks and emulators |
| Windows | `subraya-windows-x64.zip`, unzip and run `subraya.exe` |
| Linux | `subraya-linux-x64.tar.gz`, extract and run `subraya` |

`SHA256SUMS.txt` in the same release lets you check the files. On Android, update with the same file you
installed; 0.1.0 used a single `subraya-android.apk`, and either new file updates it. macOS and iOS come later.

## Getting your highlights

| From | Where the file is |
|---|---|
| Kindle | Plug it in by USB and open `documents/My Clippings.txt`. Some publishers limit how much of a book Kindle exports; Subraya skips the placeholder Kindle writes instead. |
| KOReader | In a book, open the menu, then Export highlights, and choose JSON. |
| Markdown | Each `>` quote or `-` list item becomes one highlight. A `#` or `##` heading, or `title:` in front matter, sets the book. A line like `by Ana Ruiz` under the heading sets the author. |
| CSV | Needs a column named `Highlight`, `Text` or `Quote`. `Book Title`, `Author`, `Location` and `Note` are read when present. Commas or semicolons both work. |

Importing the same file twice does not create duplicates. When Kindle keeps both the old and the edited version
of a highlight, Subraya keeps the longer one.

Not sure yet? Tap "Try the sample deck" for seven short lines written for the app.

"Back up everything" and "Export as Markdown" open the system's save screen, so you pick the folder and the app
needs no storage permission. Markdown exports bring back each highlight with its book and author if you import
them again; locations and notes are there for reading. CSV files saved by Excel in the older Windows encoding keep
their accents.

## Roadmap

1. Daily reminder notification.
2. Kobo (reading `KoboReader.sqlite` from a copy, desktop only) and KOReader's `.sdr` folders without exporting.
3. Sync between devices through a folder you already sync, with no server.
4. Home screen widget.

Ideas and bug reports are welcome in [issues](https://github.com/Dio77799/subraya/issues).

## Build from source

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.41 or newer.

```
flutter pub get
flutter test
flutter run
```

`flutter test tool/render_test.dart` redraws the icon and the screenshots above from the real widgets.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Pull requests need an agreement, [CLA.md](CLA.md), so the project
can also be offered under a commercial license to organizations. Your code stays open under AGPL.

## Support

If Subraya helps you, you can support it with the Sponsor button at the top of this page.

## Contributors

Thank you to everyone who helps build this project. When your pull request is merged, a maintainer adds you here with what you did.

- [@Dio77799](https://github.com/Dio77799): author and maintainer

## License

[AGPL 3.0 or later](LICENSE). Copyright 2026 James Velásquez.
