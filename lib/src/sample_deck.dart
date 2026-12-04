import 'models.dart';

/// A small deck written for Subraya, so the first screen has something to
/// review. No text from any published book.
List<Highlight> sampleDeck() {
  const books = ['Notes on Reading', 'Notes on Memory', 'Notes on Attention'];
  const author = 'Subraya sample deck';
  const lines = [
    'A highlight you never see again is a note you wrote to nobody.',
    'Reading fast feels like progress. Remembering is the progress.',
    'Five minutes a day beats one long weekend of rereading.',
    'The best time to review an idea is just before you would forget it.',
    'Mark less. Review more.',
    'An idea you can explain in one sentence is an idea you own.',
    'Your library is not what you read. It is what you still remember.',
  ];
  return [
    for (var i = 0; i < lines.length; i++)
      Highlight(
        text: lines[i],
        book: books[i % books.length],
        author: author,
        source: 'sample',
      ),
  ];
}
