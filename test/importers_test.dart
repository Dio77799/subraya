import 'package:flutter_test/flutter_test.dart';
import 'package:subraya/src/importers/importers.dart';
import 'package:subraya/src/models.dart';

// Every sample below was written for these tests. None of it comes from a
// published book.

void main() {
  group('Kindle', () {
    const clippings =
        '﻿Notes on Rivers (Second Edition) (Ana Ruiz)\r\n'
        '- Your Highlight on page 12 | Location 140-142 | Added on Monday, 1 January 2024 10:00:00\r\n'
        '\r\n'
        'A river   never\r\nruns twice.\r\n'
        '==========\r\n'
        'Notes on Rivers (Second Edition) (Ana Ruiz)\r\n'
        '- Your Note on page 12 | Location 141 | Added on Monday, 1 January 2024 10:01:00\r\n'
        '\r\n'
        'My own thought.\r\n'
        '==========\r\n'
        'Notes on Rivers (Second Edition) (Ana Ruiz)\r\n'
        '- Your Bookmark on page 20 | Location 300 | Added on Monday, 1 January 2024 10:02:00\r\n'
        '\r\n'
        '\r\n'
        '==========\r\n'
        'Notas del mar (José Núñez)\r\n'
        '- La subrayado en la página 3 | posición 40-41 | Añadido el lunes\r\n'
        '\r\n'
        'El mar guarda lo que olvidas.\r\n'
        '==========\r\n'
        'Notas del mar (José Núñez)\r\n'
        '- La subrayado en la página 3 | posición 40-44 | Añadido el lunes\r\n'
        '\r\n'
        'El mar guarda lo que olvidas, y lo devuelve.\r\n'
        '==========\r\n'
        'Notas del mar (José Núñez)\r\n'
        '- La subrayado en la página 9 | posición 90 | Añadido el lunes\r\n'
        '\r\n'
        '<You have reached the clipping limit for this item>\r\n'
        '==========\r\n';

    final result = parseHighlights(ImportFormat.kindle, clippings);

    test('reads title, author, text and location', () {
      final first = result.highlights.first;
      expect(first.book, 'Notes on Rivers (Second Edition)');
      expect(first.author, 'Ana Ruiz');
      expect(first.text, 'A river never runs twice.');
      expect(first.location, 'Location 140-142');
      expect(first.source, 'kindle');
    });

    test('attaches a note inside the highlight range', () {
      expect(result.highlights.first.note, 'My own thought.');
    });

    test('keeps the longer copy of an edited highlight', () {
      final sea = result.highlights.where((h) => h.book == 'Notas del mar');
      expect(sea.map((h) => h.text), [
        'El mar guarda lo que olvidas, y lo devuelve.',
      ]);
      expect(sea.single.author, 'José Núñez');
      expect(sea.single.location, 'Location 40-44');
    });

    test('skips bookmarks, duplicates and clipping limit placeholders', () {
      expect(result.highlights, hasLength(2));
      // bookmark, edited copy, placeholder (the note is merged, not skipped)
      expect(result.skipped, 3);
    });

    test('rejects a file that is not a clippings file', () {
      expect(
        () => parseHighlights(ImportFormat.kindle, 'just some text'),
        throwsA(isA<ImportFormatException>()),
      );
    });

    test('an empty file gives nothing', () {
      expect(parseHighlights(ImportFormat.kindle, '  \n').highlights, isEmpty);
    });
  });

  group('KOReader', () {
    test('reads a full export with several documents', () {
      const json = '''
{"documents": [
  {"title": "Field Notes", "author": "Lu Chen", "entries": [
    {"text": "Look twice,\\n write once.", "page": 4, "chapter": "One", "time": 1700000000, "note": "true"},
    {"text": "  ", "page": 5},
    {"page": 6}
  ]},
  {"title": "", "entries": [{"text": "No title here"}]}
]}''';
      final result = parseHighlights(ImportFormat.koreader, json);
      expect(result.highlights, hasLength(2));
      final first = result.highlights.first;
      expect(first.text, 'Look twice, write once.');
      expect(first.book, 'Field Notes');
      expect(first.author, 'Lu Chen');
      expect(first.location, 'One, Page 4');
      expect(first.note, 'true');
      expect(first.addedAt, DateTime.utc(2023, 11, 14, 22, 13, 20));
      expect(result.highlights.last.book, 'Untitled');
      expect(result.skipped, 2);
    });

    test('reads a single book export', () {
      const json = '{"title": "Solo", "entries": [{"text": "Alone is fine."}]}';
      final result = parseHighlights(ImportFormat.koreader, json);
      expect(result.highlights.single.book, 'Solo');
    });

    test('rejects invalid JSON and other JSON', () {
      expect(
        () => parseHighlights(ImportFormat.koreader, '{nope'),
        throwsA(isA<ImportFormatException>()),
      );
      expect(
        () => parseHighlights(ImportFormat.koreader, '[1, 2]'),
        throwsA(isA<ImportFormatException>()),
      );
      expect(
        () => parseHighlights(ImportFormat.koreader, '{"a": 1}'),
        throwsA(isA<ImportFormatException>()),
      );
    });
  });

  group('Markdown', () {
    test('reads front matter, quotes and list items', () {
      const md = '''---
title: "Small Habits"
author: Rosa Díaz
---

> First line of a quote
> that continues here.

A plain paragraph is ignored.

- [x] A checked item
- A list item
  that wraps.
1. A numbered one
''';
      final result = parseHighlights(ImportFormat.markdown, md);
      expect(result.highlights.map((h) => h.text), [
        'First line of a quote that continues here.',
        'A checked item',
        'A list item that wraps.',
        'A numbered one',
      ]);
      expect(result.highlights.every((h) => h.book == 'Small Habits'), isTrue);
      expect(result.highlights.first.author, 'Rosa Díaz');
    });

    test('uses headings as books and the file name as fallback', () {
      const md = '''> Before any heading

## Book Two
by Sam Lee

> Inside book two

### A subsection

> Still book two
''';
      final result = parseHighlights(
        ImportFormat.markdown,
        md,
        fallbackTitle: 'my-notes',
      );
      expect(result.highlights[0].book, 'my-notes');
      expect(result.highlights[1].book, 'Book Two');
      expect(result.highlights[1].author, 'Sam Lee');
      expect(result.highlights[2].book, 'Book Two');
    });

    test('says how to fix a file with no highlights', () {
      expect(
        () => parseHighlights(ImportFormat.markdown, 'Only prose here.'),
        throwsA(isA<ImportFormatException>()),
      );
    });
  });

  group('CSV', () {
    test('finds columns by name, handles quotes and line breaks', () {
      const csv =
          'Highlight,Book Title,Book Author,Location,Note\r\n'
          '"Commas, quotes ""and""\nbreaks",Field Notes,Lu Chen,12,a note\r\n'
          ',Empty,,,\r\n'
          '\r\n'
          'No book here,,,,\r\n';
      final result = parseHighlights(
        ImportFormat.csv,
        csv,
        fallbackTitle: 'export',
      );
      expect(result.highlights, hasLength(2));
      final first = result.highlights.first;
      expect(first.text, 'Commas, quotes "and" breaks');
      expect(first.book, 'Field Notes');
      expect(first.author, 'Lu Chen');
      expect(first.note, 'a note');
      expect(result.highlights.last.book, 'export');
      expect(result.skipped, 1);
    });

    test('works with semicolons', () {
      const csv = 'Text;Book\nUno;Libro\nDos;Libro\n';
      final result = parseHighlights(ImportFormat.csv, csv);
      expect(result.highlights.map((h) => h.text), ['Uno', 'Dos']);
    });

    test('asks for a highlight column when there is none', () {
      expect(
        () => parseHighlights(ImportFormat.csv, 'a,b\n1,2\n'),
        throwsA(isA<ImportFormatException>()),
      );
    });
  });

  test('the same highlight gets the same id even with other spacing', () {
    final a = Highlight(text: 'One  two\nthree', book: 'Book', source: 'csv');
    final b = Highlight(
      text: 'One two three',
      book: ' book ',
      source: 'kindle',
    );
    expect(a.id, b.id);
    final c = Highlight(text: 'One two three', book: 'Other', source: 'csv');
    expect(c.id, isNot(a.id));
  });
}
