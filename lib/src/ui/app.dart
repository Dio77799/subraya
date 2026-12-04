import 'package:flutter/material.dart';

import '../app_state.dart';
import 'import_page.dart';
import 'library_page.dart';
import 'review_page.dart';

class SubrayaApp extends StatelessWidget {
  const SubrayaApp({
    super.key,
    required this.state,
    required this.pickFile,
    required this.saveFile,
  });

  final AppState state;
  final PickFile pickFile;
  final SaveFile saveFile;

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF2E6B5E);
    return MaterialApp(
      title: 'Subraya',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: seed,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: HomePage(state: state, pickFile: pickFile, saveFile: saveFile),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.state,
    required this.pickFile,
    required this.saveFile,
  });

  final AppState state;
  final PickFile pickFile;
  final SaveFile saveFile;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;

  void _goTo(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final state = widget.state;
        if (!state.loaded) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final pages = [
          ReviewPage(state: state, onImport: () => _goTo(2)),
          LibraryPage(state: state),
          ImportPage(
            state: state,
            pickFile: widget.pickFile,
            saveFile: widget.saveFile,
          ),
        ];
        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                if (state.loadError != null)
                  MaterialBanner(
                    leading: const Icon(Icons.error_outline),
                    content: Text(state.loadError!),
                    actions: const [SizedBox.shrink()],
                  ),
                if (state.saveError != null)
                  MaterialBanner(
                    leading: const Icon(Icons.error_outline),
                    content: Text(state.saveError!),
                    actions: [
                      TextButton(
                        onPressed: state.retrySave,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                Expanded(child: pages[_tab]),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: _goTo,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.today_outlined),
                label: 'Review',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                label: 'Library',
              ),
              NavigationDestination(
                icon: Icon(Icons.file_open_outlined),
                label: 'Import',
              ),
            ],
          ),
        );
      },
    );
  }
}
