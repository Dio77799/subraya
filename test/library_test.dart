import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:subraya/src/app_state.dart';
import 'package:subraya/src/backup.dart';
import 'package:subraya/src/importers/importers.dart';
import 'package:subraya/src/library.dart';
import 'package:subraya/src/models.dart';
import 'package:subraya/src/sample_deck.dart';
import 'package:subraya/src/storage.dart';

class Clock {
  Clock(this.time);
  DateTime time;
  DateTime call() => time;
  void days(int n) => time = time.add(Duration(days: n));
}

List<Highlight> book(String title, int count) => [
  for (var i = 0; i < count; i++)
    Highlight(text: '$title line $i', book: title, source: 'csv'),
];

void main() {
  late Clock clock;
  late Library library;

  setUp(() {
    clock = Clock(DateTime(2026, 3, 10, 9));
    library = Library(clock: clock.call, fuzz: false, dailyGoal: 5);
  });

  test('adding the same highlights twice counts duplicates', () {
    expect(library.addAll(book('A', 3)).added, 3);
    final again = library.addAll(book('A', 4));
    expect(again.added, 1);
    expect(again.duplicates, 3);
  });

  test(
    'a session has at most maxPerBook from one book when there is variety',
    () {
      library.addAll([...book('A', 6), ...book('B', 6)]);
      final queue = library.todayQueue();
      expect(queue, hasLength(5));
      expect(queue.where((h) => h.book == 'A'), hasLength(3));
      expect(queue.where((h) => h.book == 'B'), hasLength(2));
    },
  );

  test('with one book the session is still full', () {
    library.addAll(book('A', 8));
    expect(library.todayQueue(), hasLength(5));
  });

  test('reviewing shrinks today and schedules days ahead', () {
    library.addAll(book('A', 8));
    final first = library.todayQueue().first;
    library.review(first.id, ReviewChoice.keep);
    expect(library.reviewedToday, 1);
    expect(library.remainingToday, 4);
    expect(library.todayQueue().map((h) => h.id), isNot(contains(first.id)));
    final due = library.cardFor(first.id)!.due;
    expect(
      due.isAfter(clock.time.toUtc().add(const Duration(hours: 23))),
      isTrue,
    );
  });

  test('less often waits longer than keep, and again comes back soonest', () {
    library.addAll(book('A', 3));
    final [a, b, c] = library.highlights;
    library.review(a.id, ReviewChoice.again);
    library.review(b.id, ReviewChoice.keep);
    library.review(c.id, ReviewChoice.lessOften);
    final dueA = library.cardFor(a.id)!.due;
    final dueB = library.cardFor(b.id)!.due;
    final dueC = library.cardFor(c.id)!.due;
    expect(dueA.isAfter(dueB), isFalse);
    expect(dueC.isAfter(dueB), isTrue);
  });

  test('discard takes a highlight out of review until restored', () {
    library.addAll(book('A', 2));
    final first = library.highlights.first;
    library.review(first.id, ReviewChoice.discard);
    clock.days(1);
    expect(library.todayQueue().map((h) => h.id), isNot(contains(first.id)));
    library.restore(first.id);
    expect(library.todayQueue().map((h) => h.id), contains(first.id));
  });

  test('due highlights come back on a later day', () {
    library.addAll(book('A', 1));
    final only = library.highlights.single;
    library.review(only.id, ReviewChoice.again);
    expect(library.todayQueue(), isEmpty);
    clock.days(1);
    expect(library.todayQueue().single.id, only.id);
  });

  test('done for today when the goal is reached', () {
    library.addAll(book('A', 20));
    for (final item in library.todayQueue()) {
      library.review(item.id, ReviewChoice.keep);
    }
    expect(library.todayQueue(), isEmpty);
    expect(library.remainingToday, 0);
  });

  test('streak counts days in a row and survives a day not yet reviewed', () {
    library.addAll(book('A', 30));
    expect(library.streak, 0);
    for (var day = 0; day < 3; day++) {
      library.review(library.todayQueue().first.id, ReviewChoice.keep);
      clock.days(1);
    }
    // Today has no review yet, so the streak still counts up to yesterday.
    expect(library.streak, 3);
    library.review(library.todayQueue().first.id, ReviewChoice.keep);
    expect(library.streak, 4);
    clock.days(2);
    expect(library.streak, 0);
  });

  test('reviewing an unknown id is an error', () {
    expect(
      () => library.review('nope', ReviewChoice.keep),
      throwsArgumentError,
    );
  });

  group('backup', () {
    test('round trip keeps highlights, schedule, discarded and streak', () {
      library.addAll([...book('A', 3), ...sampleDeck()]);
      final [a, b, ...] = library.highlights;
      library.review(a.id, ReviewChoice.keep);
      library.review(b.id, ReviewChoice.discard);
      final text = exportBackup(library);

      final copy = Library(clock: clock.call, fuzz: false);
      copy.loadJson(readBackup(text));
      expect(copy.length, library.length);
      expect(copy.dailyGoal, 5);
      expect(copy.isDiscarded(b.id), isTrue);
      expect(copy.cardFor(a.id)!.due, library.cardFor(a.id)!.due);
      expect(copy.streak, 1);
      expect(exportBackup(copy), text);
    });

    test('rejects files that are not a backup or are too new', () {
      expect(() => readBackup('nope'), throwsA(isA<ImportFormatException>()));
      expect(
        () => readBackup('{"a":1}'),
        throwsA(isA<ImportFormatException>()),
      );
      expect(
        () => readBackup('{"format":"subraya","version":2}'),
        throwsA(isA<ImportFormatException>()),
      );
    });

    test('Markdown export imports back to the same highlights', () {
      library.addAll([
        Highlight(
          text: 'Line one\nwith a break',
          book: 'Field Notes',
          author: 'Lu Chen',
          location: 'Page 4',
          note: 'mine',
          source: 'kindle',
        ),
        Highlight(text: 'No author here', book: 'Loose', source: 'csv'),
      ]);
      final md = exportMarkdown(library);
      final back = parseHighlights(ImportFormat.markdown, md).highlights;
      expect(back.map((h) => h.id), library.highlights.map((h) => h.id));
      expect(back.first.author, 'Lu Chen');
    });
  });

  group('AppState', () {
    test('saves after each change and loads it again', () async {
      final storage = MemoryStorage();
      final state = AppState(storage);
      await state.load();
      await state.addAll(sampleDeck());
      expect(jsonDecode(storage.data!)['highlights'], hasLength(7));

      final reopened = AppState(storage);
      await reopened.load();
      expect(reopened.library.length, 7);
    });

    test('never overwrites a library it could not read', () async {
      final storage = MemoryStorage('{broken');
      final state = AppState(storage);
      await state.load();
      expect(state.loadError, isNotNull);
      expect(() => state.addAll(sampleDeck()), throwsStateError);
      expect(storage.data, '{broken');
    });

    test(
      'a bad backup changes nothing, a good one replaces and saves',
      () async {
        final storage = MemoryStorage();
        final state = AppState(storage);
        await state.load();
        await state.addAll(book('A', 2));
        await expectLater(
          state.restoreBackup('{"format":"other"}'),
          throwsA(isA<ImportFormatException>()),
        );
        expect(state.library.length, 2);

        final other = Library()..addAll(sampleDeck());
        expect(await state.restoreBackup(exportBackup(other)), 7);
        expect(state.library.length, 7);
        expect(jsonDecode(storage.data!)['highlights'], hasLength(7));
      },
    );

    test('a good backup also clears a load error', () async {
      final storage = MemoryStorage('{broken');
      final state = AppState(storage);
      await state.load();
      await state.restoreBackup(exportBackup(Library()..addAll(sampleDeck())));
      expect(state.loadError, isNull);
      expect(jsonDecode(storage.data!)['highlights'], hasLength(7));
    });
  });
}
