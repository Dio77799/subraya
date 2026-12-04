import '../models.dart';

final _heading = RegExp(r'^(#{1,6})\s+(.*?)(?:\s+#+)?\s*$');
final _thematicBreak = RegExp(r'^\s{0,3}([-*_])(?:\s*\1){2,}\s*$');
final _bullet = RegExp(r'^\s{0,3}(?:[-*+]|\d+[.)])\s+(.*)$');
final _author = RegExp(
  r'^[*_]*(?:by\s+|author[*_]*\s*:[*_]*\s*)(.+?)[*_]*$',
  caseSensitive: false,
);
final _frontMatterField = RegExp(
  r'^(title|author)\s*:\s*(.*)$',
  caseSensitive: false,
);

/// Parses a Markdown file of highlights.
///
/// Each block quote (`>`) or list item (`-`, `*`, `1.`) becomes one highlight.
/// The book title comes from YAML front matter (`title:`), or from the nearest
/// level 1 or level 2 heading. A line like `by Ana Ruiz` or `Author: Ana Ruiz`
/// right after that heading sets the author. Plain paragraphs are ignored.
ImportResult parseMarkdownHighlights(
  String content, {
  String fallbackTitle = 'Untitled',
}) {
  final lines = content
      .replaceAll('﻿', '')
      .replaceAll('\r\n', '\n')
      .split('\n');
  var book = fallbackTitle;
  var author = '';
  var index = 0;

  if (lines.isNotEmpty && lines.first.trim() == '---') {
    final end = lines.indexWhere((l) => l.trim() == '---', 1);
    if (end > 0) {
      for (final line in lines.sublist(1, end)) {
        final match = _frontMatterField.firstMatch(line.trim());
        if (match == null) continue;
        final value = _unquote(match.group(2)!.trim());
        if (match.group(1)!.toLowerCase() == 'title') {
          if (value.isNotEmpty) book = value;
        } else {
          author = value;
        }
      }
      index = end + 1;
    }
  }

  final highlights = <Highlight>[];
  final buffer = <String>[];
  String? mode; // 'quote' or 'bullet'
  var expectAuthor = false;

  void flush() {
    final text = normalizeText(buffer.join(' '));
    if (text.isNotEmpty) {
      highlights.add(
        Highlight(text: text, book: book, author: author, source: 'markdown'),
      );
    }
    buffer.clear();
    mode = null;
  }

  for (; index < lines.length; index++) {
    final line = lines[index];
    final trimmed = line.trim();

    final heading = _heading.firstMatch(trimmed);
    if (heading != null) {
      flush();
      if (heading.group(1)!.length <= 2) {
        final title = heading.group(2)!.trim();
        book = title.isEmpty ? fallbackTitle : title;
        author = '';
        expectAuthor = true;
      }
      continue;
    }

    if (expectAuthor && trimmed.isNotEmpty) {
      expectAuthor = false;
      final match = _author.firstMatch(trimmed);
      if (match != null && mode == null) {
        author = match.group(1)!.trim();
        continue;
      }
    }

    if (trimmed.startsWith('>')) {
      if (mode != 'quote') flush();
      mode = 'quote';
      buffer.add(trimmed.replaceFirst(RegExp(r'^>\s?'), ''));
      continue;
    }

    if (_thematicBreak.hasMatch(line)) {
      flush();
      continue;
    }

    final bullet = _bullet.firstMatch(line);
    if (bullet != null) {
      flush();
      mode = 'bullet';
      buffer.add(_stripCheckbox(bullet.group(1)!));
      continue;
    }

    if (trimmed.isEmpty) {
      flush();
      continue;
    }

    if (mode == 'bullet' && line.startsWith(RegExp(r'\s{2,}'))) {
      buffer.add(trimmed);
      continue;
    }

    // A plain paragraph ends any open quote or item and is ignored.
    flush();
  }
  flush();

  if (highlights.isEmpty && content.trim().isNotEmpty) {
    throw const ImportFormatException(
      'No highlights found. Put each highlight in a "> " quote or a "- " list item.',
    );
  }
  return ImportResult(highlights);
}

String _unquote(String value) {
  if (value.length >= 2 &&
      ((value.startsWith('"') && value.endsWith('"')) ||
          (value.startsWith("'") && value.endsWith("'")))) {
    return value.substring(1, value.length - 1);
  }
  return value;
}

String _stripCheckbox(String value) =>
    value.replaceFirst(RegExp(r'^\[[ xX]\]\s+'), '');
