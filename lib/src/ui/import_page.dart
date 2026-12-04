import 'package:flutter/material.dart';

import '../app_state.dart';
import '../backup.dart';
import '../importers/importers.dart';
import '../models.dart';
import '../sample_deck.dart';

/// A file the user picked: its name and its text.
typedef PickedFile = ({String name, String content});

/// Opens a file picker that shows files with these extensions. Returns null
/// if the user cancels.
typedef PickFile =
    Future<PickedFile?> Function(String label, List<String> extensions);

/// Saves [content] where the user chooses. Returns a short message for the
/// user, or null if they cancelled.
typedef SaveFile =
    Future<String?> Function(String suggestedName, String content);

class ImportPage extends StatelessWidget {
  const ImportPage({
    super.key,
    required this.state,
    required this.pickFile,
    required this.saveFile,
  });

  final AppState state;
  final PickFile pickFile;
  final SaveFile saveFile;

  Future<void> _export(BuildContext context, {required bool markdown}) async {
    final messenger = ScaffoldMessenger.of(context);
    final content = markdown
        ? exportMarkdown(state.library)
        : exportBackup(state.library);
    final name = markdown ? 'subraya-highlights.md' : 'subraya-backup.json';
    String? message;
    try {
      message = await saveFile(name, content);
    } catch (error) {
      message = 'Could not save the file: $error';
    }
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _restore(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await pickFile('Subraya backup', const ['json']);
    if (file == null || !context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore this backup?'),
        content: const Text(
          'Your current highlights and review history will be replaced by the ones in the backup.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    String message;
    try {
      final count = await state.restoreBackup(file.content);
      message = 'Restored $count highlights.';
    } on ImportFormatException catch (error) {
      message = error.message;
    } catch (error) {
      message = 'Could not restore that file: $error';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _import(BuildContext context, ImportFormat format) async {
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      final file = await pickFile(format.label, format.extensions);
      if (file == null) return;
      final title = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
      final parsed = parseHighlights(
        format,
        file.content,
        fallbackTitle: title,
      );
      final added = await state.addAll(parsed.highlights);
      message = 'Added ${added.added} highlights';
      if (added.duplicates > 0) {
        message += ', ${added.duplicates} already in your library';
      }
      if (parsed.skipped > 0) message += ', ${parsed.skipped} entries skipped';
      message += '.';
    } on ImportFormatException catch (error) {
      message = error.message;
    } catch (error) {
      message = 'Could not import that file: $error';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'Import highlights',
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text(
            'Files are read on this device. Subraya has no account, no server and no analytics.',
          ),
        ),
        for (final format in ImportFormat.values)
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: Text(format.label),
            subtitle: Text(format.hint),
            enabled: !state.locked,
            onTap: () => _import(context, format),
          ),
        const ListTile(
          enabled: false,
          leading: Icon(Icons.upload_file),
          title: Text('Kobo'),
          subtitle: Text('Coming later'),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.auto_stories_outlined),
          title: const Text('Sample deck'),
          subtitle: const Text('Seven short lines written for Subraya'),
          enabled: !state.locked,
          onTap: () async {
            final messenger = ScaffoldMessenger.of(context);
            final added = await state.addAll(sampleDeck());
            messenger.showSnackBar(
              SnackBar(
                content: Text('Added ${added.added} sample highlights.'),
              ),
            );
          },
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text('Your data', style: theme.textTheme.titleMedium),
        ),
        ListTile(
          leading: const Icon(Icons.save_alt),
          title: const Text('Back up everything'),
          subtitle: const Text(
            'Highlights, review history and streak, as one JSON file',
          ),
          enabled: !state.locked && !state.library.isEmpty,
          onTap: () => _export(context, markdown: false),
        ),
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: const Text('Export as Markdown'),
          subtitle: const Text('One section per book, readable anywhere'),
          enabled: !state.locked && !state.library.isEmpty,
          onTap: () => _export(context, markdown: true),
        ),
        ListTile(
          leading: const Icon(Icons.restore),
          title: const Text('Restore a backup'),
          subtitle: const Text('Replaces what is in the app now'),
          onTap: () => _restore(context),
        ),
      ],
    );
  }
}
