import 'package:ruddr_server/src/pages/markdown_page.dart';
import 'package:test/test.dart';

// A Markdown page with a long run of letters and no space in it, as a key or a
// line of base64 is, drawn as fast as any other.

void main() {
  test('Given a Markdown file with one word of 65,000 letters, '
      'when its page is drawn, '
      'then the page holds the word whole, drawn in a moment.', () {
    final word = 'a' * 65000;
    final clock = Stopwatch()..start();

    final page = markdownPage('# Keys\n\n$word\n');

    final took = clock.elapsed;
    // Far more than a page takes on a busy computer, and far less than the
    // minute or more one read again from each of its characters does.
    const aMoment = Duration(seconds: 5);
    expect((page.contains(word), took < aMoment), (true, true));
  });
}
