import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Where the library is saved. The app only ever writes to a local file.
abstract class Storage {
  Future<String?> read();
  Future<void> write(String data);
}

/// Saves the library as one JSON file in the app's private support folder.
class FileStorage implements Storage {
  FileStorage([this._directory]);

  Directory? _directory;

  Future<File> _file() async {
    _directory ??= await getApplicationSupportDirectory();
    await _directory!.create(recursive: true);
    return File('${_directory!.path}${Platform.pathSeparator}library.json');
  }

  @override
  Future<String?> read() async {
    final file = await _file();
    if (!await file.exists()) return null;
    return utf8.decode(await file.readAsBytes(), allowMalformed: true);
  }

  @override
  Future<void> write(String data) async {
    final file = await _file();
    // Write to a temporary file first so a crash never leaves half a library.
    final temp = File(
      '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await temp.writeAsString(data, flush: true);
      await temp.rename(file.path);
    } catch (_) {
      if (await temp.exists()) await temp.delete();
      rethrow;
    }
  }
}

/// Keeps the library in memory. Used by tests.
class MemoryStorage implements Storage {
  MemoryStorage([this.data]);

  String? data;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String data) async => this.data = data;
}
