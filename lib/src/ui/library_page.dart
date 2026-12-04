import 'package:flutter/material.dart';

import '../app_state.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, required this.state});

  final AppState state;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final library = widget.state.library;
    final query = _query.toLowerCase();
    final items = library.highlights
        .where(
          (h) =>
              query.isEmpty ||
              h.text.toLowerCase().contains(query) ||
              h.book.toLowerCase().contains(query) ||
              h.author.toLowerCase().contains(query),
        )
        .toList();
    final books = library.highlights.map((h) => h.book).toSet().length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Search ${library.length} highlights from $books books',
              border: const OutlineInputBorder(),
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('Nothing here yet.'))
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final discarded = library.isDiscarded(item.id);
                    return ListTile(
                      title: Text(
                        item.text,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: discarded
                            ? TextStyle(color: Theme.of(context).disabledColor)
                            : null,
                      ),
                      subtitle: Text(
                        [
                          item.book,
                          if (item.author.isNotEmpty) item.author,
                          if (discarded) 'not in review',
                        ].join(' · '),
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'delete') widget.state.remove(item.id);
                          if (action == 'restore') {
                            widget.state.restore(item.id);
                          }
                        },
                        itemBuilder: (_) => [
                          if (discarded)
                            const PopupMenuItem(
                              value: 'restore',
                              child: Text('Back to review'),
                            ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
