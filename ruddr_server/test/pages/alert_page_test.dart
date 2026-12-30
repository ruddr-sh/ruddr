import 'package:ruddr_server/src/pages/markdown_page.dart';
import 'package:test/test.dart';

/// GitHub's alerts in a Markdown file's page (A714; docs.md, *You type into the
/// page*): a quote that says its kind, its name over its words.
void main() {
  group(
    'Given the page drawn of a Markdown file with a tip on lines 3 to 4, and a plain quote on line 6,',
    () {
      const markdown = '''
# Tides

> [!TIP]
> Go at **slack water**.

> The pier is wet.
''';
      late String page;

      setUpAll(() {
        page = markdownPage(markdown);
      });

      test(
        'when the tip is read, '
        'then it is a quote that says its kind and its lines, its marker gone.',
        () {
          expect(
            page,
            contains('<blockquote data-alert="tip" data-lines="3-4">'),
          );
          expect(page, isNot(contains('[!TIP]')));
        },
      );

      test(
        'when the tip is read, '
        'then its name stands before its words, its icon left out for a screen reader.',
        () {
          expect(
            page,
            matches(
              RegExp(
                r'<p class="alert-name"><svg [^>]*aria-hidden="true">.*</svg>'
                r'Tip</p>\s*<p>Go at <strong>slack water</strong>\.</p>',
              ),
            ),
          );
        },
      );

      test(
        'when the plain quote is read, '
        'then it says no kind and has no name.',
        () {
          expect(
            page,
            matches(
              RegExp(
                r'<blockquote data-lines="6-6">\s*<p>The pier is wet\.</p>',
              ),
            ),
          );
        },
      );

      test(
        'when the tip\'s lines 3-4 are drawn again from the file, '
        'then the drawing is the tip\'s element in the page drawn whole.',
        () {
          final again = markdownBlock(
            markdown,
            from: 3,
            to: 4,
            item: false,
          )!;

          expect(again, contains('Tip</p>'));
          expect(page, contains(again));
        },
      );
    },
  );
}
