import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subraya/src/app_state.dart';
import 'package:subraya/src/storage.dart';
import 'package:subraya/src/ui/app.dart';
import 'package:subraya/src/ui/import_page.dart';

Future<AppState> pumpApp(
  WidgetTester tester, {
  PickedFile? picked,
  List<String>? saved,
}) async {
  final state = AppState(MemoryStorage());
  await state.load();
  await tester.pumpWidget(
    SubrayaApp(
      state: state,
      pickFile: (label, extensions) async => picked,
      saveFile: (name, content) async {
        saved?.add(content);
        return 'Saved $name';
      },
    ),
  );
  return state;
}

void main() {
  testWidgets('first run offers the sample deck and reviews it', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    expect(find.text('No highlights yet'), findsOneWidget);

    await tester.tap(find.text('Try the sample deck'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 7 today'), findsOneWidget);
    final first = tester
        .widget<SelectableText>(find.byKey(const Key('highlight-text')))
        .data;

    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 7 today'), findsOneWidget);
    expect(
      tester
          .widget<SelectableText>(find.byKey(const Key('highlight-text')))
          .data,
      isNot(first),
    );
    expect(find.text('1 day streak'), findsOneWidget);
    expect(state.library.reviewedToday, 1);
  });

  testWidgets('imports a Kindle file picked from disk', (tester) async {
    final state = await pumpApp(
      tester,
      picked: (
        name: 'My Clippings.txt',
        content:
            'Book (Author)\n- Your Highlight on Location 1-2 | Added\n\nHello there.\n==========\n',
      ),
    );
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kindle'));
    await tester.pumpAndSettle();
    expect(find.text('Added 1 highlights.'), findsOneWidget);
    expect(state.library.highlights.single.text, 'Hello there.');
  });

  testWidgets('a wrong file shows why and adds nothing', (tester) async {
    final state = await pumpApp(
      tester,
      picked: (name: 'notes.txt', content: 'not clippings'),
    );
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kindle'));
    await tester.pumpAndSettle();
    expect(find.textContaining('does not look like a Kindle'), findsOneWidget);
    expect(state.library.isEmpty, isTrue);
  });

  testWidgets('backs up and searches the library', (tester) async {
    final saved = <String>[];
    final state = await pumpApp(tester, saved: saved);
    await tester.tap(find.text('Try the sample deck'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Back up everything'), 100);
    await tester.tap(find.text('Back up everything'));
    await tester.pumpAndSettle();
    expect(saved.single, contains('"format": "subraya"'));
    expect(find.text('Saved subraya-backup.json'), findsOneWidget);

    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'mark less');
    await tester.pumpAndSettle();
    expect(find.text('Mark less. Review more.'), findsOneWidget);
    expect(find.byType(ListTile), findsOneWidget);
    expect(state.library.length, 7);
  });
}
