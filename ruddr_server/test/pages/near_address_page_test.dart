import 'package:ruddr_server/src/pages/markdown_page.dart';
import 'package:test/test.dart';

// A Markdown page links what a message does: a bare address on your PC too.

void main() {
  test(
    "Given a Markdown file naming localhost's address with two questions in it, "
    'when its page is drawn, '
    'then the address is a link to it, written as HTML holds one.',
    () {
      final page = markdownPage(
        'It runs at http://localhost:3000/tide?berth=4&day=2 now.',
      );

      expect(
        page,
        contains(
          '<a href="http://localhost:3000/tide?berth=4&amp;day=2">'
          'http://localhost:3000/tide?berth=4&amp;day=2</a> now.',
        ),
      );
    },
  );
}
