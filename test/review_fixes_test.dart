import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:subraya/src/app_state.dart';
import 'package:subraya/src/backup.dart';
import 'package:subraya/src/decode.dart';
import 'package:subraya/src/importers/importers.dart';
import 'package:subraya/src/library.dart';
import 'package:subraya/src/models.dart';
import 'package:subraya/src/sample_deck.dart';
import 'package:subraya/src/storage.dart';

/// Storage whose writes finish in the order the test chooses.
class SlowStorage implements Storage {
  final writes = <Completer<void>>[];
  final started = <String>[];
  String? data;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String value) {
    started.add(value);
    final done = Completer<void>();
    writes.add(done);
    return done.future.then((_) => data = value);
  }
}

class FailingStorage implements Storage {
  bool fail = true;
  String? data;
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String value) async {
    if (fail) throw StateError('disk full');
    data = value;
  }
}

String kindle(List<(String, String)> entries) => [
  for (final (location, text) in entries)
    'Book (Author)\n- Your Highlight on Location $location | Added\n\n$text\n==========\n',
].join();

void main() {
  test('saves run one at a time and the newest state wins', () async {
    final storage = SlowStorage();
    final state = AppState(storage);
    await state.load();
    final first = state.addAll(sampleDeck().take(1));
    await pumpEventQueue();
    expect(storage.started, hasLength(1));
    // A change while the first write is still running.
    final second = state.addAll(sampleDeck().skip(1));
    final third = state.setDailyGoal(10);
    await pumpEventQueue();
    expect(storage.started, hasLength(1), reason: 'waits for the first write');
    storage.writes[0].complete();
    await pumpEventQueue();
    expect(storage.started, hasLength(2), reason: 'both changes in one write');
    storage.writes[1].complete();
    await Future.wait([first, second, third]);
    final saved = jsonDecode(storage.data!);
    expect(saved['highlights'], hasLength(7));
    expect(saved['dailyGoal'], 10);
  });

  test('a failed save is reported and the next good one clears it', () async {
    final storage = FailingStorage();
    final state = AppState(storage);
    await state.load();
    await state.addAll(sampleDeck());
    expect(state.saveError, contains('disk full'));
    storage.fail = false;
    await state.setDailyGoal(10);
    expect(state.saveError, isNull);
    expect(storage.data, isNotNull);
  });

  test('a library that cannot be read is locked and left empty', () async {
    final good = jsonDecode(exportBackup(Library()..addAll(sampleDeck())));
    (good['highlights'] as List).add({'text': 5});
    final storage = MemoryStorage(jsonEncode(good));
    final state = AppState(storage);
    await state.load();
    expect(state.locked, isTrue);
    expect(state.library.isEmpty, isTrue, reason: 'no half loaded library');
    expect(() => state.addAll(sampleDeck()), throwsStateError);
    expect(storage.data, jsonEncode(good));
  });

  test('a damaged backup changes nothing', () async {
    final state = AppState(MemoryStorage());
    await state.load();
    await state.addAll(sampleDeck());
    final bad = jsonDecode(exportBackup(Library()..addAll(sampleDeck())));
    (bad['highlights'] as List).add({'text': 5});
    await expectLater(
      state.restoreBackup(jsonEncode(bad)),
      throwsA(isA<ImportFormatException>()),
    );
    expect(state.library.length, 7);
    expect(
      () => readBackup('{"format":"subraya","version":1}'),
      throwsA(isA<ImportFormatException>()),
    );
    expect(
      () => readBackup('{"format":"subraya","version":-1,"highlights":[]}'),
      throwsA(isA<ImportFormatException>()),
    );
  });

  test('a backup with an impossible daily goal keeps a sane one', () {
    final library = Library(dailyGoal: 7);
    library.loadJson({'dailyGoal': 0, 'highlights': []});
    expect(library.dailyGoal, 7);
  });

  test('reviewed at night, ready the next morning', () {
    var time = DateTime(2026, 3, 10, 22);
    final library = Library(clock: () => time, fuzz: false);
    library.addAll([Highlight(text: 'x', book: 'b', source: 'csv')]);
    library.review(library.highlights.single.id, ReviewChoice.again);
    time = DateTime(2026, 3, 11, 7);
    expect(library.todayQueue(), hasLength(1));
  });

  group('Kindle edits', () {
    test('far apart highlights are both kept', () {
      final result = parseHighlights(
        ImportFormat.kindle,
        kindle([('10', 'Love.'), ('900', 'Love is patient, love is kind.')]),
      );
      expect(result.highlights, hasLength(2));
    });

    test('an edit keeps the note of the first version', () {
      const text =
          'Book (Author)\n- Your Highlight on Location 40-41 | Added\n\nShort one.\n==========\n'
          'Book (Author)\n- Your Note on Location 41 | Added\n\nmine\n==========\n'
          'Book (Author)\n- Your Highlight on Location 40-45 | Added\n\nShort one, now longer.\n==========\n';
      final result = parseHighlights(ImportFormat.kindle, text);
      expect(result.highlights.single.text, 'Short one, now longer.');
      expect(result.highlights.single.note, 'mine');
    });
  });

  group('Markdown', () {
    test('keeps a # inside a title and skips horizontal rules', () {
      const md = '# Learn C#\n\n> one\n\n- - -\n\n***\n\n> two\n';
      final result = parseHighlights(ImportFormat.markdown, md);
      expect(result.highlights.map((h) => h.text), ['one', 'two']);
      expect(result.highlights.first.book, 'Learn C#');
    });

    test('an empty front matter title uses the file name', () {
      const md = '---\ntitle: ""\n---\n> one\n';
      final result = parseHighlights(
        ImportFormat.markdown,
        md,
        fallbackTitle: 'notes',
      );
      expect(result.highlights.single.book, 'notes');
    });
  });

  test('odd CSV and KOReader values give a clear result', () {
    expect(parseHighlights(ImportFormat.csv, '"').highlights, isEmpty);
    final ko = parseHighlights(
      ImportFormat.koreader,
      '{"title":"T","entries":[{"text":"a","time":99999999999999}]}',
    );
    expect(ko.highlights.single.text, 'a');
  });

  test('Windows 1252 files keep their accents', () {
    // "Línea;Libro" then a quote with curly quotes, as Excel saves them.
    final bytes = [
      ...latin1.encode('Text;Book\nL'), 0xED, ...latin1.encode('nea '), //
      0x93, ...latin1.encode('uno'), 0x94, ...latin1.encode(';Libro\n'),
    ];
    final text = decodeText(bytes);
    expect(text, contains('Línea “uno”'));
    expect(decodeText(utf8.encode('Línea')), 'Línea');
  });
}
