import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'backup.dart';
import 'library.dart';
import 'models.dart';
import 'storage.dart';

/// Holds the library for the UI and saves it after every change.
class AppState extends ChangeNotifier {
  AppState(this.storage, {Library? library}) : library = library ?? Library();

  final Storage storage;
  final Library library;
  bool loaded = false;
  String? loadError;

  Future<void> load() async {
    try {
      final raw = await storage.read();
      if (raw != null && raw.trim().isNotEmpty) {
        library.loadJson(jsonDecode(raw) as Map<String, dynamic>);
      }
    } catch (error) {
      // Never overwrite a file we could not read.
      loadError = 'Could not read your saved library: $error';
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    if (loadError != null) return;
    await storage.write(exportBackup(library));
  }

  /// Replaces the whole library with a backup made by [exportBackup].
  /// Throws [ImportFormatException] and changes nothing if the file is not one.
  Future<int> restoreBackup(String content) async {
    final data = readBackup(content);
    final restored = Library();
    restored.loadJson(data);
    library.loadJson(data);
    // A good backup also fixes a library that could not be read at start.
    loadError = null;
    notifyListeners();
    await _save();
    return restored.length;
  }

  Future<AddResult> addAll(Iterable<Highlight> items) async {
    final result = library.addAll(items);
    notifyListeners();
    await _save();
    return result;
  }

  Future<void> review(String id, ReviewChoice choice) async {
    library.review(id, choice);
    notifyListeners();
    await _save();
  }

  Future<void> remove(String id) async {
    library.remove(id);
    notifyListeners();
    await _save();
  }

  Future<void> restore(String id) async {
    library.restore(id);
    notifyListeners();
    await _save();
  }

  Future<void> setDailyGoal(int goal) async {
    library.dailyGoal = goal;
    notifyListeners();
    await _save();
  }
}
