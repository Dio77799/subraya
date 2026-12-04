import 'package:flutter/material.dart';

import '../app_state.dart';
import '../library.dart';
import '../sample_deck.dart';

class ReviewPage extends StatelessWidget {
  const ReviewPage({super.key, required this.state, required this.onImport});

  final AppState state;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final library = state.library;
    final theme = Theme.of(context);

    if (state.locked) {
      return _Message(
        icon: Icons.error_outline,
        title: 'Your library could not be read',
        body: 'Nothing was changed. Restore a backup to keep going.',
        actions: [
          FilledButton(
            onPressed: onImport,
            child: const Text('Restore a backup'),
          ),
        ],
      );
    }

    if (library.isEmpty) {
      return _Message(
        icon: Icons.format_quote,
        title: 'No highlights yet',
        body:
            'Import highlights from your reader, or try a few sample ones first.',
        actions: [
          FilledButton(
            onPressed: onImport,
            child: const Text('Import highlights'),
          ),
          OutlinedButton(
            onPressed: () => state.addAll(sampleDeck()),
            child: const Text('Try the sample deck'),
          ),
        ],
      );
    }

    final queue = library.todayQueue();
    final done = library.reviewedToday;
    final total = done + queue.length;

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          Text(
            queue.isEmpty
                ? '$done reviewed today'
                : '${done + 1} of $total today',
            style: theme.textTheme.titleMedium,
          ),
          const Spacer(),
          Icon(Icons.local_fire_department, color: theme.colorScheme.tertiary),
          const SizedBox(width: 4),
          Text(
            '${library.streak} day streak',
            key: const Key('streak'),
            style: theme.textTheme.titleMedium,
          ),
          PopupMenuButton<int>(
            tooltip: 'Daily goal',
            icon: const Icon(Icons.tune),
            onSelected: state.setDailyGoal,
            itemBuilder: (_) => [
              for (final goal in const [5, 7, 10, 15])
                CheckedPopupMenuItem(
                  value: goal,
                  checked: library.dailyGoal == goal,
                  child: Text('$goal a day'),
                ),
            ],
          ),
        ],
      ),
    );

    if (queue.isEmpty) {
      return Column(
        children: [
          header,
          Expanded(
            child: _Message(
              icon: Icons.check_circle_outline,
              title: 'Done for today',
              body: 'Come back tomorrow. Your highlights will be waiting.',
            ),
          ),
        ],
      );
    }

    final current = queue.first;
    return Column(
      children: [
        header,
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Card(
                  key: ValueKey(current.id),
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.format_quote,
                          color: theme.colorScheme.primary,
                          size: 32,
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          current.text,
                          key: const Key('highlight-text'),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            height: 1.4,
                          ),
                        ),
                        if (current.note != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            'Note: ${current.note}',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                        const SizedBox(height: 24),
                        Text(current.book, style: theme.textTheme.titleMedium),
                        if (current.author.isNotEmpty ||
                            current.location != null)
                          Text(
                            [
                              if (current.author.isNotEmpty) current.author,
                              if (current.location != null) current.location!,
                            ].join(' · '),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final choice in ReviewChoice.values)
                Tooltip(
                  message: choice.hint,
                  child: choice == ReviewChoice.keep
                      ? FilledButton(
                          onPressed: () => state.review(current.id, choice),
                          child: Text(choice.label),
                        )
                      : OutlinedButton(
                          onPressed: () => state.review(current.id, choice),
                          child: Text(choice.label),
                        ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(body, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: actions,
            ),
          ],
        ),
      ),
    );
  }
}
