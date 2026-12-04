/// A single highlight taken from a book or document.
class Highlight {
  Highlight({
    required this.text,
    required this.book,
    this.author = '',
    this.location,
    this.note,
    required this.source,
    DateTime? addedAt,
  }) : addedAt = addedAt ?? DateTime.now().toUtc(),
       id = highlightId(book, text);

  /// Stable id built from the book title and the highlight text, so the same
  /// highlight imported twice is detected as a duplicate.
  final String id;
  final String text;
  final String book;
  final String author;
  final String? location;
  final String? note;

  /// Where it came from: `kindle`, `koreader`, `markdown`, `csv` or `sample`.
  final String source;
  final DateTime addedAt;

  Map<String, dynamic> toJson() => {
    'text': text,
    'book': book,
    'author': author,
    if (location != null) 'location': location,
    if (note != null) 'note': note,
    'source': source,
    'addedAt': addedAt.toIso8601String(),
  };

  static Highlight fromJson(Map<String, dynamic> json) => Highlight(
    text: json['text'] as String,
    book: json['book'] as String,
    author: (json['author'] as String?) ?? '',
    location: json['location'] as String?,
    note: json['note'] as String?,
    source: (json['source'] as String?) ?? 'unknown',
    addedAt: DateTime.tryParse((json['addedAt'] as String?) ?? ''),
  );
}

/// Collapses whitespace so small formatting differences do not create
/// duplicates.
String normalizeText(String value) =>
    value.replaceAll('﻿', '').replaceAll(RegExp(r'\s+'), ' ').trim();

String highlightId(String book, String text) {
  final key =
      '${normalizeText(book).toLowerCase()}\u0000${normalizeText(text)}';
  return '${_fnv1a(key, 0x811c9dc5).toRadixString(16).padLeft(8, '0')}'
      '${_fnv1a(key, 0x050c5d1f).toRadixString(16).padLeft(8, '0')}';
}

int _fnv1a(String input, int seed) {
  var hash = seed;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash;
}

/// What an importer returns: the highlights it found and how many entries it
/// skipped on purpose (bookmarks, empty entries, notes without text).
class ImportResult {
  const ImportResult(this.highlights, {this.skipped = 0});

  final List<Highlight> highlights;
  final int skipped;
}

/// Thrown when a file does not look like the chosen format.
class ImportFormatException implements Exception {
  const ImportFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}
