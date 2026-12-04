import '../models.dart';

const _textColumns = ['highlight', 'text', 'quote', 'content', 'excerpt'];
const _bookColumns = ['book title', 'book', 'title', 'source', 'document'];
const _authorColumns = ['book author', 'author', 'authors'];
const _locationColumns = ['location', 'page', 'position'];
const _noteColumns = ['note', 'notes', 'comment'];

/// Parses a CSV file with a header row.
///
/// The highlight column is found by name (`Highlight`, `Text`, `Quote`,
/// `Content` or `Excerpt`, any case). Book, author, location and note columns
/// are optional. Commas and semicolons both work as separators, and quoted
/// fields may contain separators, quotes (`""`) and line breaks.
ImportResult parseCsvHighlights(
  String content, {
  String fallbackTitle = 'Untitled',
}) {
  final cleaned = content.replaceAll('﻿', '');
  if (cleaned.trim().isEmpty) return const ImportResult([]);

  final rows = parseCsv(cleaned, separator: _guessSeparator(cleaned));
  if (rows.isEmpty) return const ImportResult([]);
  final header = rows.first.map((h) => h.trim().toLowerCase()).toList();
  final textIndex = _find(header, _textColumns);
  if (textIndex == null) {
    throw const ImportFormatException(
      'No highlight column found. Name one column "Highlight", "Text" or "Quote".',
    );
  }
  final bookIndex = _find(header, _bookColumns);
  final authorIndex = _find(header, _authorColumns);
  final locationIndex = _find(header, _locationColumns);
  final noteIndex = _find(header, _noteColumns);

  String? cell(List<String> row, int? index) {
    if (index == null || index >= row.length) return null;
    final value = row[index].trim();
    return value.isEmpty ? null : value;
  }

  final highlights = <Highlight>[];
  var skipped = 0;
  for (final row in rows.skip(1)) {
    if (row.every((c) => c.trim().isEmpty)) continue;
    final text = normalizeText(cell(row, textIndex) ?? '');
    if (text.isEmpty) {
      skipped++;
      continue;
    }
    highlights.add(
      Highlight(
        text: text,
        book: cell(row, bookIndex) ?? fallbackTitle,
        author: cell(row, authorIndex) ?? '',
        location: cell(row, locationIndex),
        note: cell(row, noteIndex),
        source: 'csv',
      ),
    );
  }
  return ImportResult(highlights, skipped: skipped);
}

int? _find(List<String> header, List<String> names) {
  for (final name in names) {
    final index = header.indexOf(name);
    if (index >= 0) return index;
  }
  return null;
}

String _guessSeparator(String content) {
  final firstLine = content.split('\n').first;
  return ';'.allMatches(firstLine).length > ','.allMatches(firstLine).length
      ? ';'
      : ',';
}

/// A small RFC 4180 style CSV reader.
List<List<String>> parseCsv(String input, {String separator = ','}) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var inQuotes = false;
  var i = 0;

  void endField() {
    row.add(field.toString());
    field.clear();
  }

  void endRow() {
    endField();
    rows.add(row);
    row = <String>[];
  }

  while (i < input.length) {
    final char = input[i];
    if (inQuotes) {
      if (char == '"') {
        if (i + 1 < input.length && input[i + 1] == '"') {
          field.write('"');
          i += 2;
          continue;
        }
        inQuotes = false;
      } else {
        field.write(char);
      }
      i++;
      continue;
    }
    if (char == '"' && field.isEmpty) {
      inQuotes = true;
    } else if (char == separator) {
      endField();
    } else if (char == '\n') {
      endRow();
    } else if (char != '\r') {
      field.write(char);
    }
    i++;
  }
  if (field.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}
