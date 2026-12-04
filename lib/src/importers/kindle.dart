import '../models.dart';

const _separator = '==========';

final _locationPattern = RegExp(
  r'(?:location|loc\.|posición|position|emplacement|posizione|posição)\s+(\d+(?:-\d+)?)',
  caseSensitive: false,
);
final _pagePattern = RegExp(
  r'(?:page|página|seite|pagina)\s+(\d+(?:-\d+)?)',
  caseSensitive: false,
);
const _bookmarkWords = [
  'bookmark',
  'marcador',
  'lesezeichen',
  'signet',
  'segnalibro',
];
const _highlightWords = [
  'highlight',
  'subrayado',
  'markierung',
  'surlignement',
  'evidenziazione',
  'destaque',
];
const _noteWords = ['note', 'nota', 'notiz'];

/// Parses the `My Clippings.txt` file that Kindle readers keep in their
/// `documents` folder.
///
/// Bookmarks are skipped. A note is attached to the highlight it follows when
/// its location falls inside that highlight; other notes are skipped. When
/// Kindle stores an edited highlight twice, only the longer one is kept.
ImportResult parseKindleClippings(String content) {
  final cleaned = content.replaceAll('﻿', '').replaceAll('\r\n', '\n');
  if (cleaned.trim().isEmpty) return const ImportResult([]);
  if (!cleaned.contains(_separator)) {
    throw const ImportFormatException(
      'This does not look like a Kindle "My Clippings.txt" file.',
    );
  }

  final highlights = <Highlight>[];
  final lastIndexByBook = <String, int>{};
  var skipped = 0;

  for (final rawEntry in cleaned.split(_separator)) {
    final lines = rawEntry.split('\n').map((l) => l.trimRight()).toList();
    while (lines.isNotEmpty && lines.first.trim().isEmpty) {
      lines.removeAt(0);
    }
    if (lines.isEmpty) continue;
    if (lines.length < 2) {
      skipped++;
      continue;
    }

    final (book, author) = _splitTitleLine(lines[0].trim());
    final meta = lines[1].trim();
    final text = normalizeText(lines.skip(2).join('\n'));
    final metaLower = meta.toLowerCase();

    if (_bookmarkWords.any(metaLower.contains) || text.isEmpty) {
      skipped++;
      continue;
    }
    if (text.startsWith('<') && text.endsWith('>')) {
      // Kindle writes a placeholder like "<You have reached the clipping
      // limit for this item>" instead of the text.
      skipped++;
      continue;
    }

    final location = _location(meta);
    final isHighlight = _highlightWords.any(metaLower.contains);
    final isNote = !isHighlight && _noteWords.any(metaLower.contains);

    if (isNote) {
      final index = lastIndexByBook[book];
      if (index != null &&
          _noteBelongsTo(location, highlights[index].location)) {
        final previous = highlights[index];
        highlights[index] = Highlight(
          text: previous.text,
          book: previous.book,
          author: previous.author,
          location: previous.location,
          note: text,
          source: 'kindle',
        );
      } else {
        skipped++;
      }
      continue;
    }

    final highlight = Highlight(
      text: text,
      book: book,
      author: author,
      location: location,
      source: 'kindle',
    );

    final previousIndex = lastIndexByBook[book];
    if (previousIndex != null) {
      final previous = highlights[previousIndex];
      if (_rangesTouch(location, previous.location) &&
          _isEditOf(text, previous.text) &&
          _closeEnough(location, text, previous.text)) {
        // An edited highlight: keep the longer version, and the note.
        if (text.length > previous.text.length) {
          highlights[previousIndex] = Highlight(
            text: text,
            book: book,
            author: author,
            location: location,
            note: previous.note,
            source: 'kindle',
          );
        }
        skipped++;
        continue;
      }
    }

    lastIndexByBook[book] = highlights.length;
    highlights.add(highlight);
  }

  return ImportResult(highlights, skipped: skipped);
}

/// Splits "Title (Author)" into its parts. Handles parentheses inside the
/// title, like "Notes (Second Edition) (Ana Ruiz)".
(String, String) _splitTitleLine(String line) {
  if (!line.endsWith(')')) return (line, '');
  var depth = 0;
  for (var i = line.length - 1; i >= 0; i--) {
    final char = line[i];
    if (char == ')') depth++;
    if (char == '(') depth--;
    if (depth == 0) {
      final title = line.substring(0, i).trim();
      final author = line.substring(i + 1, line.length - 1).trim();
      if (title.isEmpty) return (line, '');
      return (title, author);
    }
  }
  return (line, '');
}

String? _location(String meta) {
  final location = _locationPattern.firstMatch(meta);
  if (location != null) return 'Location ${location.group(1)}';
  final page = _pagePattern.firstMatch(meta);
  if (page != null) return 'Page ${page.group(1)}';
  return null;
}

bool _noteBelongsTo(String? noteLocation, String? highlightLocation) {
  if (noteLocation == null || highlightLocation == null) return false;
  final note = _range(noteLocation);
  final highlight = _range(highlightLocation);
  if (note == null || highlight == null) return false;
  return note.$1 >= highlight.$1 && note.$1 <= highlight.$2;
}

(int, int)? _range(String location) {
  final match = RegExp(r'(\d+)(?:-(\d+))?').firstMatch(location);
  if (match == null) return null;
  final start = int.parse(match.group(1)!);
  final endText = match.group(2);
  var end = endText == null ? start : int.parse(endText);
  if (end < start) end = start;
  return (start, end);
}

/// Kindle keeps both copies when a highlight is extended. The old copy often
/// ends with punctuation that the new one replaces ("forget." becomes
/// "forget, and then"), so trailing punctuation is ignored.
bool _isEditOf(String a, String b) {
  final shortA = _trimEnd(a);
  final shortB = _trimEnd(b);
  if (shortA.isEmpty || shortB.isEmpty) return false;
  return a.contains(shortB) || b.contains(shortA);
}

String _trimEnd(String value) =>
    value.replaceFirst(RegExp(r"""[\s.,;:!?…'"”’)\]]+$"""), '');

/// Both locations known and overlapping or next to each other. Without
/// locations two highlights are never merged.
bool _rangesTouch(String? a, String? b) {
  if (a == null || b == null) return false;
  final ra = _range(a);
  final rb = _range(b);
  if (ra == null || rb == null) return false;
  return ra.$1 <= rb.$2 + 1 && rb.$1 <= ra.$2 + 1;
}

/// Kindle locations are fine grained, so touching ranges are enough. A page
/// holds many highlights, so on a page the two texts must also be of similar
/// length: "Love." and a whole paragraph that starts with it stay separate.
bool _closeEnough(String? location, String a, String b) {
  if (location == null || !location.startsWith('Page')) return true;
  final shorter = a.length < b.length ? a.length : b.length;
  final longer = a.length < b.length ? b.length : a.length;
  return shorter * 2 >= longer;
}
