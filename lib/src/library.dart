import 'dart:collection';

import 'package:fsrs/fsrs.dart' as fsrs;

import 'models.dart';

/// How the reader answers a highlight during review.
///
/// A highlight is not a question with a right answer, so the buttons say how
/// often the reader wants to see it again. Each one maps to an FSRS rating.
enum ReviewChoice {
  again('Again', 'See it again soon'),
  keep('Keep', 'Normal spacing'),
  lessOften('Less often', 'Longer spacing'),
  discard('Discard', 'Stop reviewing it');

  const ReviewChoice(this.label, this.hint);

  final String label;
  final String hint;
}

/// Result of adding imported highlights to the library.
class AddResult {
  const AddResult(this.added, this.duplicates);

  final int added;
  final int duplicates;
}

/// All highlights, their review schedule and the daily review log.
///
/// Everything here is plain data that can be saved as JSON. Nothing is sent
/// anywhere.
class Library {
  Library({
    DateTime Function()? clock,
    bool fuzz = true,
    this.dailyGoal = 7,
    this.maxPerBook = 3,
  }) : _clock = clock ?? DateTime.now,
       // No minute level learning steps: a highlight is reviewed at most once
       // a day, so every answer schedules it a whole number of days ahead.
       scheduler = fsrs.Scheduler(
         learningSteps: const [],
         relearningSteps: const [],
         enableFuzzing: fuzz,
       );

  final DateTime Function() _clock;
  final fsrs.Scheduler scheduler;

  /// How many highlights a daily session shows.
  int dailyGoal;

  /// At most this many highlights from the same book in one session.
  int maxPerBook;

  final _highlights = <String, Highlight>{};
  final _cards = <String, fsrs.Card>{};
  final _discarded = <String>{};
  final _reviewsPerDay = SplayTreeMap<String, int>();

  DateTime get now => _clock();

  List<Highlight> get highlights => List.unmodifiable(_highlights.values);
  int get length => _highlights.length;
  bool get isEmpty => _highlights.isEmpty;
  bool isDiscarded(String id) => _discarded.contains(id);
  fsrs.Card? cardFor(String id) => _cards[id];

  AddResult addAll(Iterable<Highlight> items) {
    var added = 0;
    var duplicates = 0;
    for (final item in items) {
      if (_highlights.containsKey(item.id)) {
        duplicates++;
      } else {
        _highlights[item.id] = item;
        added++;
      }
    }
    return AddResult(added, duplicates);
  }

  void remove(String id) {
    _highlights.remove(id);
    _cards.remove(id);
    _discarded.remove(id);
  }

  void restore(String id) => _discarded.remove(id);

  int reviewedOn(DateTime day) => _reviewsPerDay[_dayKey(day)] ?? 0;
  int get reviewedToday => reviewedOn(now);

  /// How many highlights are left in today's session.
  int get remainingToday {
    final left = dailyGoal - reviewedToday;
    return left < 0 ? 0 : left;
  }

  /// Highlights for today's session: due ones first (oldest due first), then
  /// new ones in import order, without more than [maxPerBook] from one book.
  List<Highlight> todayQueue() {
    final limit = remainingToday;
    if (limit == 0) return const [];
    // Anything due before tomorrow starts counts as due today, so a highlight
    // reviewed at night is ready the next morning.
    final today = now;
    final endOfToday = DateTime(today.year, today.month, today.day + 1).toUtc();
    final due = <Highlight>[];
    final fresh = <Highlight>[];
    for (final item in _highlights.values) {
      if (_discarded.contains(item.id)) continue;
      final card = _cards[item.id];
      if (card == null) {
        fresh.add(item);
      } else if (card.due.isBefore(endOfToday)) {
        due.add(item);
      }
    }
    due.sort((a, b) => _cards[a.id]!.due.compareTo(_cards[b.id]!.due));

    final perBook = <String, int>{};
    final queue = <Highlight>[];
    for (final item in [...due, ...fresh]) {
      if (queue.length >= limit) break;
      final count = perBook[item.book] ?? 0;
      if (count >= maxPerBook) continue;
      perBook[item.book] = count + 1;
      queue.add(item);
    }
    // With only one or two books there is not enough variety for the cap, so
    // fill the rest of the session anyway.
    if (queue.length < limit) {
      for (final item in [...due, ...fresh]) {
        if (queue.length >= limit) break;
        if (!queue.contains(item)) queue.add(item);
      }
    }
    return queue;
  }

  /// Records an answer and schedules the next review.
  void review(String id, ReviewChoice choice) {
    if (!_highlights.containsKey(id)) {
      throw ArgumentError.value(id, 'id', 'Unknown highlight');
    }
    final current = now;
    _reviewsPerDay.update(_dayKey(current), (v) => v + 1, ifAbsent: () => 1);
    if (choice == ReviewChoice.discard) {
      _discarded.add(id);
      return;
    }
    final rating = switch (choice) {
      ReviewChoice.again => fsrs.Rating.again,
      ReviewChoice.keep => fsrs.Rating.good,
      ReviewChoice.lessOften => fsrs.Rating.easy,
      ReviewChoice.discard => throw StateError('unreachable'),
    };
    final card =
        _cards[id] ??
        fsrs.Card(cardId: _cards.length + 1, due: current.toUtc());
    final result = scheduler.reviewCard(
      card,
      rating,
      reviewDateTime: current.toUtc(),
    );
    _cards[id] = result.card;
  }

  /// Days in a row with at least one review, counting today if it has one,
  /// otherwise ending yesterday.
  int get streak {
    var day = DateTime(now.year, now.month, now.day);
    if (reviewedOn(day) == 0) day = DateTime(day.year, day.month, day.day - 1);
    var count = 0;
    while (reviewedOn(day) > 0) {
      count++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return count;
  }

  static String _dayKey(DateTime time) {
    final local = time.isUtc ? time.toLocal() : time;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }

  Map<String, dynamic> toJson() => {
    'format': 'subraya',
    'version': 1,
    'dailyGoal': dailyGoal,
    'highlights': [
      for (final item in _highlights.values) {'id': item.id, ...item.toJson()},
    ],
    'cards': {for (final e in _cards.entries) e.key: e.value.toMap()},
    'discarded': _discarded.toList(),
    'reviewsPerDay': Map<String, int>.from(_reviewsPerDay),
  };

  /// Replaces everything with the data from [toJson]. The data is read in
  /// full first, so a broken file throws and leaves the library as it was.
  void loadJson(Map<String, dynamic> json) {
    final goal = json['dailyGoal'];
    final highlights = json['highlights'] ?? const [];
    if (highlights is! List) {
      throw const FormatException('"highlights" must be a list');
    }
    final newHighlights = <String, Highlight>{};
    for (final raw in highlights) {
      final item = Highlight.fromJson(Map<String, dynamic>.from(raw as Map));
      newHighlights[item.id] = item;
    }
    final newCards = <String, fsrs.Card>{};
    final cards = Map<String, dynamic>.from(json['cards'] as Map? ?? const {});
    for (final entry in cards.entries) {
      if (!newHighlights.containsKey(entry.key)) continue;
      final map = Map<String, dynamic>.from(entry.value as Map);
      for (final key in ['stability', 'difficulty']) {
        final value = map[key];
        if (value is num) map[key] = value.toDouble();
      }
      newCards[entry.key] = fsrs.Card.fromMap(map);
    }
    final newDiscarded = (json['discarded'] as List? ?? const [])
        .cast<String>()
        .where(newHighlights.containsKey)
        .toSet();
    final perDay = Map<String, dynamic>.from(
      json['reviewsPerDay'] as Map? ?? const {},
    );
    final newPerDay = {
      for (final e in perDay.entries) e.key: (e.value as num).toInt(),
    };

    _highlights
      ..clear()
      ..addAll(newHighlights);
    _cards
      ..clear()
      ..addAll(newCards);
    _discarded
      ..clear()
      ..addAll(newDiscarded);
    _reviewsPerDay
      ..clear()
      ..addAll(newPerDay);
    if (goal is num && goal >= 1 && goal <= 50) dailyGoal = goal.toInt();
  }
}
