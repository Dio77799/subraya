import 'dart:convert';

import '../models.dart';

/// Parses the JSON file written by the KOReader exporter plugin.
///
/// Works with a single book (`{"title", "author", "entries"}`) and with a
/// full export (`{"documents": [...]}`). Entries without text, like image
/// only highlights, are skipped.
ImportResult parseKoreaderJson(String content) {
  final Object? decoded;
  try {
    decoded = jsonDecode(content.replaceAll('﻿', ''));
  } on FormatException {
    throw const ImportFormatException('This file is not valid JSON.');
  }
  if (decoded is! Map<String, dynamic>) {
    throw const ImportFormatException(
      'This does not look like a KOReader export.',
    );
  }

  final List<Object?> documents;
  if (decoded['documents'] is List) {
    documents = decoded['documents'] as List<Object?>;
  } else if (decoded['entries'] is List) {
    documents = [decoded];
  } else {
    throw const ImportFormatException(
      'This does not look like a KOReader export.',
    );
  }

  final highlights = <Highlight>[];
  var skipped = 0;
  for (final document in documents.whereType<Map<String, dynamic>>()) {
    final book = _string(document['title']) ?? 'Untitled';
    final author = _string(document['author']) ?? '';
    final entries = document['entries'];
    if (entries is! List) continue;
    for (final entry in entries) {
      if (entry is! Map<String, dynamic>) {
        skipped++;
        continue;
      }
      final text = normalizeText(_string(entry['text']) ?? '');
      if (text.isEmpty) {
        skipped++;
        continue;
      }
      final page = entry['page'];
      final chapter = _string(entry['chapter']);
      final location = [
        if (chapter != null && chapter.isNotEmpty) chapter,
        if (page != null) 'Page $page',
      ].join(', ');
      final time = entry['time'];
      highlights.add(
        Highlight(
          text: text,
          book: book,
          author: author,
          location: location.isEmpty ? null : location,
          note: _string(entry['note']),
          source: 'koreader',
          addedAt: _time(time),
        ),
      );
    }
  }
  return ImportResult(highlights, skipped: skipped);
}

String? _string(Object? value) {
  if (value is String) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  return null;
}

/// Seconds since 1970, if the value is a plausible date.
DateTime? _time(Object? value) {
  if (value is! int || value < 0 || value > 32503680000) return null;
  return DateTime.fromMillisecondsSinceEpoch(value * 1000, isUtc: true);
}
