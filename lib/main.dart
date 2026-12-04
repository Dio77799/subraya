import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'src/app_state.dart';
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
      XTypeGroup(
        label: label,
        extensions: extensions,
        mimeTypes: {for (final e in extensions) ?_mimeTypes[e]}.toList(),
      ),
    ],
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return (name: file.name, content: utf8.decode(bytes, allowMalformed: true));
}

Future<String?> saveWithSystemDialog(
  String suggestedName,
  String content,
) async {
  if (Platform.isAndroid || Platform.isIOS) {
    // The file picker cannot save files on phones, and Subraya asks for no
    // storage permission, so the text goes to the clipboard instead.
    await Clipboard.setData(ClipboardData(text: content));
    return 'Copied to the clipboard. Paste it into a note or a file to keep it.';
  }
  final location = await getSaveLocation(suggestedName: suggestedName);
  if (location == null) return null;
  await File(location.path).writeAsString(content, flush: true);
  return 'Saved to ${location.path}';
}
