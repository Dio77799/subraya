import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:subraya/src/app_state.dart';
import 'package:subraya/src/decode.dart';
import 'package:subraya/src/importers/importers.dart';
import 'package:subraya/src/sample_deck.dart';
import 'package:subraya/src/storage.dart';

class FlakyStorage implements Storage {
  bool fail = true;
  String? data;
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String value) async {
    if (fail) throw StateError('disk full');
    data = value;
  }
}

void main() {
  test(
    'an empty saved file locks the app instead of being overwritten',
    () async {
      final storage = MemoryStorage('');
      final state = AppState(storage);
      await state.load();
      expect(state.locked, isTrue);
      expect(storage.data, '');
    },
  );

  test('Try again saves after a failure without another change', () async {
    final storage = FlakyStorage();
    final state = AppState(storage);
    await state.load();
    await state.addAll(sampleDeck());
    expect(state.saveError, isNotNull);
    storage.fail = false;
    await state.retrySave();
    expect(state.saveError, isNull);
    expect(jsonDecode(storage.data!)['highlights'], hasLength(7));
  });

  group('decodeText', () {
    test('UTF 8 with one broken byte keeps its accents', () {
      final bytes = [...utf8.encode('Línea uno'), 0xFF, ...utf8.encode(' más')];
      expect(decodeText(bytes), startsWith('Línea uno'));
      expect(decodeText(bytes), endsWith(' más'));
    });

    test('a real Windows 1252 file is not mistaken for UTF 8', () {
      // "Canción,¡QUÉ”": É (C9) followed by ” (94) looks like one UTF 8 pair.
      final bytes = [
        ...latin1.encode('Canci'), 0xF3, ...latin1.encode('n,'), 0xA1, //
        ...latin1.encode('QU'), 0xC9, 0x94,
      ];
      expect(decodeText(bytes), 'Canción,¡QUÉ”');
    });

    test('emoji and a single accent with a broken byte stay UTF 8', () {
      final emoji = [...utf8.encode('café 😀😀 libro'), 0xFF];
      expect(decodeText(emoji), startsWith('café 😀😀 libro'));
      final one = [...utf8.encode('Canción'), 0x92];
      expect(decodeText(one), startsWith('Canción'));
    });

    test('UTF 16 with a byte order mark', () {
      const text = 'Highlight,Book\nCañón,Libro\n';
      final le = [
        0xFF,
        0xFE,
        for (final u in text.codeUnits) ...[u & 0xFF, u >> 8],
      ];
      final be = [
        0xFE,
        0xFF,
        for (final u in text.codeUnits) ...[u >> 8, u & 0xFF],
      ];
      expect(decodeText(le), text);
      expect(decodeText(be), text);
    });
  });

  test('Kindle PDF: a short and a long highlight on the same page stay apart', () {
    const clippings =
        'Book (Author)\n- Your Highlight on page 4 | Added\n\nLove.\n==========\n'
        'Book (Author)\n- Your Highlight on page 4 | Added\n\nLove. It is patient, it is kind, and it keeps no record.\n==========\n';
    final result = parseHighlights(ImportFormat.kindle, clippings);
    expect(result.highlights, hasLength(2));
  });

  test('Kindle PDF: an extended highlight on the same page is still merged', () {
    const clippings =
        'Book (Author)\n- Your Highlight on page 4 | Added\n\nThe river runs\n==========\n'
        'Book (Author)\n- Your Highlight on page 4 | Added\n\nThe river runs to the sea.\n==========\n';
    final result = parseHighlights(ImportFormat.kindle, clippings);
    expect(result.highlights.single.text, 'The river runs to the sea.');
  });
}
