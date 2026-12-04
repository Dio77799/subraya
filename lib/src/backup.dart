import 'dart:convert';

import 'library.dart';
import 'models.dart';

/// Full backup: highlights, review schedule, discarded ones and the streak.
/// [restoreBackup] reads it back.
String exportBackup(Library library) =>
    const JsonEncoder.withIndent(' ').convert(library.toJson());

/// Checks that [content] is a Subraya backup and returns its data.
Map<String, dynamic> readBackup(String content) {
  final Object? decoded;
  try {
    decoded = jsonDecode(content.replaceAll('﻿', ''));
  } on FormatException {
    throw const ImportFormatException('This file is not valid JSON.');
  }
  if (decoded is! Map<String, dynamic> || decoded['format'] != 'subraya') {
    throw const ImportFormatException('This is not a Subraya backup.');
  }
  final version = decoded['version'];
  if (version is! int || version < 1) {
    throw const ImportFormatException('This backup has no valid version.');
  }
  if (version > 1) {
    throw const ImportFormatException(
      'This backup was made by a newer version of Subraya. Update the app first.',
    );
  }
  if (decoded['highlights'] is! List) {
    throw const ImportFormatException('This backup has no highlights list.');
  }
  return decoded;
}

/// All highlights as Markdown, one section per book. Importing it again with
/// the Markdown importer brings back each highlight with its book and author;
/// locations and notes are written for reading and are not read back.
String exportMarkdown(Library library) {
  final byBook = <String, List<Highlight>>{};
  for (final item in library.highlights) {
    byBook.putIfAbsent(item.book, () => []).add(item);
  }
  final out = StringBuffer();
  var first = true;
  for (final entry in byBook.entries) {
    if (!first) out.writeln();
    first = false;
    out.writeln('## ${_oneLine(entry.key)}');
    final author = entry.value.first.author;
    if (author.isNotEmpty) {
      out.writeln();
      out.writeln('by ${_oneLine(author)}');
    }
    for (final item in entry.value) {
      out.writeln();
      out.writeln('> ${_oneLine(item.text)}');
      final extra = [
        if (item.location != null) item.location!,
        if (item.note != null) 'Note: ${item.note}',
      ];
      if (extra.isNotEmpty) {
        out.writeln();
        out.writeln(_oneLine(extra.join(' · ')));
      }
    }
  }
  return out.toString();
}

String _oneLine(String value) => normalizeText(value);
