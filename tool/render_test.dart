// Renders the app icon and the README screenshots with the real app widgets.
//
//   flutter test tool/render_test.dart
//
// Fonts come from the Flutter SDK cache (FLUTTER_ROOT), so text is real text
// and not the test font. Output goes to assets/ and android/app/src/main/res/.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subraya/src/app_state.dart';
import 'package:subraya/src/library.dart';
import 'package:subraya/src/sample_deck.dart';
import 'package:subraya/src/storage.dart';
import 'package:subraya/src/ui/app.dart';

const green = Color(0xFF2E6B5E);
const marker = Color(0xFFF2C94C);

class IconPainter extends CustomPainter {
  IconPainter({this.background = true});

  final bool background;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    if (background) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(s * 0.22)),
        Paint()..color = green,
      );
    }
    // Three lines of text, the middle one highlighted.
    final line = Paint()
      ..color = Colors.white
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * 0.075;
    final left = s * 0.24;
    final right = s * 0.76;
    canvas.drawRRect(
      RRect.fromLTRBR(
        left - s * 0.05,
        s * 0.40,
        right + s * 0.05,
        s * 0.60,
        Radius.circular(s * 0.03),
      ),
      Paint()..color = marker,
    );
    canvas.drawLine(Offset(left, s * 0.32), Offset(right, s * 0.32), line);
    canvas.drawLine(
      Offset(left, s * 0.5),
      Offset(right, s * 0.5),
      line..color = green,
    );
    canvas.drawLine(
      Offset(left, s * 0.68),
      Offset(s * 0.58, s * 0.68),
      line..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Future<void> loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('$dir/$name').readAsBytes());
  final roboto = FontLoader('Roboto')
    ..addFont(read('roboto-regular.ttf'))
    ..addFont(read('roboto-medium.ttf'))
    ..addFont(read('roboto-bold.ttf'));
  final icons = FontLoader('MaterialIcons')
    ..addFont(read('materialicons-regular.otf'));
  await roboto.load();
  await icons.load();
}

Future<void> capture(WidgetTester tester, String path) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('shot')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
  });
}

Future<void> renderSize(
  WidgetTester tester,
  Widget child,
  Size size,
  String path,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    RepaintBoundary(key: const Key('shot'), child: child),
  );
  await tester.pumpAndSettle();
  await capture(tester, path);
}

void main() {
  setUpAll(loadFonts);

  testWidgets('icon', (tester) async {
    const sizes = {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    };
    for (final entry in sizes.entries) {
      final size = entry.value.toDouble();
      await renderSize(
        tester,
        CustomPaint(painter: IconPainter(), size: Size(size, size)),
        Size(size, size),
        'android/app/src/main/res/mipmap-${entry.key}/ic_launcher.png',
      );
    }
    for (final size in [16, 32, 48, 256, 512]) {
      await renderSize(
        tester,
        CustomPaint(
          painter: IconPainter(),
          size: Size(size.toDouble(), size.toDouble()),
        ),
        Size(size.toDouble(), size.toDouble()),
        'assets/icon/icon-$size.png',
      );
    }
    addTearDown(tester.view.reset);
  });

  Future<void> shot(
    WidgetTester tester,
    String path, {
    required Brightness brightness,
    required Future<void> Function(AppState state) prepare,
    String? tab,
  }) async {
    final library = Library(dailyGoal: 7);
    final state = AppState(MemoryStorage(), library: library);
    await state.load();
    await prepare(state);
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 2.5;
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('shot'),
        child: SubrayaApp(
          state: state,
          pickFile: (_, _) async => null,
          saveFile: (_, _) async => null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (tab != null) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
    }
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('shot')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
    });
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }

  Future<void> withSample(AppState state) async {
    await state.addAll(sampleDeck());
    // Two answered already, so the header shows progress and a streak.
    final queue = state.library.todayQueue();
    await state.review(queue[0].id, ReviewChoice.keep);
    await state.review(queue[1].id, ReviewChoice.lessOften);
  }

  testWidgets('review light', (tester) async {
    await shot(
      tester,
      'assets/screenshots/review-light.png',
      brightness: Brightness.light,
      prepare: withSample,
    );
  });

  testWidgets('review dark', (tester) async {
    await shot(
      tester,
      'assets/screenshots/review-dark.png',
      brightness: Brightness.dark,
      prepare: withSample,
    );
  });

  testWidgets('import', (tester) async {
    await shot(
      tester,
      'assets/screenshots/import.png',
      brightness: Brightness.light,
      prepare: withSample,
      tab: 'Import',
    );
  });

  testWidgets('library', (tester) async {
    await shot(
      tester,
      'assets/screenshots/library.png',
      brightness: Brightness.light,
      prepare: withSample,
      tab: 'Library',
    );
  });
}
