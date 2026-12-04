import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'src/app_state.dart';
import 'src/decode.dart';
import 'src/storage.dart';
import 'src/ui/app.dart';
import 'src/ui/import_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState(FileStorage());
  runApp(
    SubrayaApp(
      state: state,
      pickFile: pickWithSystemDialog,
      saveFile: saveWithSystemDialog,
    ),
  );
  await state.load();
}

const _mimeTypes = {
  'txt': 'text/plain',
  'json': 'application/json',
  'md': 'text/markdown',
  'markdown': 'text/markdown',
  'csv': 'text/csv',
};

Future<PickedFile?> pickWithSystemDialog(
  String label,
  List<String> extensions,
) async {
  final file = await openFile(
    acceptedTypeGroups: [
      Platform.isAndroid
          // Android file providers often report .json, .md and .csv as
          // application/octet-stream, so a type filter would hide them. The
          // importer checks the content anyway.
          ? XTypeGroup(label: label, mimeTypes: const ['*/*'])
          : XTypeGroup(
              label: label,
              extensions: extensions,
              mimeTypes: {for (final e in extensions) ?_mimeTypes[e]}.toList(),
            ),
    ],
  );
  if (file == null) return null;
  return (name: file.name, content: decodeText(await file.readAsBytes()));
}

const _saveChannel = MethodChannel('subraya/save');

Future<String?> saveWithSystemDialog(
  String suggestedName,
  String content,
) async {
  final bytes = Uint8List.fromList(utf8.encode(content));
  if (Platform.isAndroid) {
    // The system "Save as" screen: no storage permission needed.
    final saved = await _saveChannel.invokeMethod<String>('save', {
      'name': suggestedName,
      'mime': _mimeTypes[suggestedName.split('.').last] ?? 'text/plain',
      'bytes': bytes,
    });
    return saved == null ? null : 'Saved $suggestedName.';
  }
  final location = await getSaveLocation(suggestedName: suggestedName);
  if (location == null) return null;
  await File(location.path).writeAsBytes(bytes, flush: true);
  return 'Saved to ${location.path}';
}
