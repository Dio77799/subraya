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

  /// Set when the saved library exists but could not be read. Until a backup
  /// is restored the app changes nothing, so the file is never overwritten.
  String? loadError;

  /// Set when the last save failed. Cleared by the next save that works.
  String? saveError;

  bool get locked => loadError != null;

  Future<void> _saving = Future.value();
  bool _dirty = false;

  Future<void> load() async {
    try {
      final raw = await storage.read();
      if (raw != null && raw.trim().isEmpty) {
        throw const FormatException('the file is empty');
      }
      if (raw != null) {
        library.loadJson(jsonDecode(raw) as Map<String, dynamic>);
      }
    } catch (error) {
      loadError =
          'Could not read your saved library ($error). Nothing will be '
          'changed until you restore a backup from the Import tab.';
    }
    loaded = true;
    notifyListeners();
  }

  /// Saves one at a time, always the newest state. A change made while a save
  /// is running is written by the next one.
  Future<void> _save() {
    if (locked) return _saving;
    _dirty = true;
    _saving = _saving.then((_) async {
      if (!_dirty) return;
      _dirty = false;
      try {
        await storage.write(exportBackup(library));
        if (saveError != null) {
          saveError = null;
          notifyListeners();
        }
      } catch (error) {
        saveError = 'Could not save your library: $error';
        notifyListeners();
      }
    });
    return _saving;
  }

  /// Tries the last failed save again.
  Future<void> retrySave() {
    _dirty = true;
    return _save();
  }

  void _checkUnlocked() {
    if (locked) throw StateError(loadError!);
  }

  /// Replaces the whole library with a backup made by [exportBackup].
  /// Throws [ImportFormatException] and changes nothing if the file is not one.
  Future<int> restoreBackup(String content) async {
    final data = readBackup(content);
    try {
      library.loadJson(data);
    } catch (error) {
      throw ImportFormatException('This backup is damaged: $error');
    }
    // A good backup also fixes a library that could not be read at start.
    loadError = null;
    notifyListeners();
    await _save();
    return library.length;
  }

  Future<AddResult> addAll(Iterable<Highlight> items) async {
    _checkUnlocked();
    final result = library.addAll(items);
    notifyListeners();
    await _save();
    return result;
  }

  Future<void> review(String id, ReviewChoice choice) async {
    _checkUnlocked();
    library.review(id, choice);
    notifyListeners();
    await _save();
  }

  Future<void> remove(String id) async {
    _checkUnlocked();
    library.remove(id);
    notifyListeners();
    await _save();
  }

  Future<void> restore(String id) async {
    _checkUnlocked();
    library.restore(id);
    notifyListeners();
    await _save();
  }

  Future<void> setDailyGoal(int goal) async {
    _checkUnlocked();
    library.dailyGoal = goal;
    notifyListeners();
    await _save();
  }
}
