import '../models.dart';
import 'csv.dart';
import 'kindle.dart';
import 'koreader.dart';
import 'markdown.dart';

/// The file formats Subraya can read.
enum ImportFormat {
  kindle('Kindle', 'My Clippings.txt from the documents folder', ['txt']),
  koreader('KOReader', 'JSON file from the highlight exporter', ['json']),
  markdown('Markdown', 'Quotes or list items, one highlight each', [
    'md',
    'markdown',
    'txt',
  ]),
  csv('CSV', 'A table with a Highlight column', ['csv']);

  const ImportFormat(this.label, this.hint, this.extensions);

  final String label;
  final String hint;
  final List<String> extensions;
}

ImportResult parseHighlights(
  ImportFormat format,
  String content, {
  String fallbackTitle = 'Untitled',
}) {
  return switch (format) {
    ImportFormat.kindle => parseKindleClippings(content),
    ImportFormat.koreader => parseKoreaderJson(content),
    ImportFormat.markdown => parseMarkdownHighlights(
      content,
      fallbackTitle: fallbackTitle,
    ),
    ImportFormat.csv => parseCsvHighlights(
      content,
      fallbackTitle: fallbackTitle,
    ),
  };
}
