import 'dart:convert';

/// Reads a text file. UTF 8 first; if that fails the file is most likely
/// Windows 1252, which is what Excel uses for CSV on many Windows setups.
String decodeText(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return String.fromCharCodes(bytes.map(_cp1252));
  }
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
