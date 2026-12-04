import 'dart:convert';

/// Reads a text file: UTF 16 when it starts with a byte order mark, UTF 8
/// otherwise. Files that are not UTF 8 at all are most likely Windows 1252,
/// which is what Excel uses for CSV on many Windows setups.
String decodeText(List<int> bytes) {
  if (bytes.length >= 2) {
    final b0 = bytes[0], b1 = bytes[1];
    if (b0 == 0xFF && b1 == 0xFE) return _utf16(bytes.sublist(2), little: true);
    if (b0 == 0xFE && b1 == 0xFF) {
      return _utf16(bytes.sublist(2), little: false);
    }
  }
  try {
    return utf8.decode(bytes);
  } on FormatException {
    // Mostly real UTF 8 sequences with a broken byte or two: still UTF 8.
    final (good, bad) = _utf8Score(bytes);
    if (good > 0 && good >= bad) {
      return utf8.decode(bytes, allowMalformed: true);
    }
    return String.fromCharCodes(bytes.map(_cp1252));
  }
}

String _utf16(List<int> bytes, {required bool little}) {
  final units = <int>[
    for (var i = 0; i + 1 < bytes.length; i += 2)
      little ? bytes[i] | (bytes[i + 1] << 8) : (bytes[i] << 8) | bytes[i + 1],
  ];
  return String.fromCharCodes(units);
}

/// Counts well formed two, three and four byte UTF 8 sequences, and high bytes
/// that are not part of one.
(int, int) _utf8Score(List<int> b) {
  var count = 0;
  var bad = 0;
  bool cont(int i) => i < b.length && b[i] & 0xC0 == 0x80;
  for (var i = 0; i < b.length; i++) {
    final c = b[i];
    if (c >= 0xC2 && c <= 0xDF && cont(i + 1)) {
      count++;
      i += 1;
    } else if (c >= 0xE0 && c <= 0xEF && cont(i + 1) && cont(i + 2)) {
      count++;
      i += 2;
    } else if (c >= 0xF0 &&
        c <= 0xF4 &&
        cont(i + 1) &&
        cont(i + 2) &&
        cont(i + 3)) {
      count++;
      i += 3;
    } else if (c >= 0x80) {
      bad++;
    }
  }
  return (count, bad);
}

// Windows 1252 differs from Latin 1 only in 0x80 to 0x9F.
const _high = [
  0x20AC, 0xFFFD, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, //
  0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0xFFFD, 0x017D, 0xFFFD,
  0xFFFD, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
  0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0xFFFD, 0x017E, 0x0178,
];

int _cp1252(int byte) =>
    byte >= 0x80 && byte <= 0x9F ? _high[byte - 0x80] : byte;
