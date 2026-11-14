import 'package:ruddr_client/content_types.dart';
import 'package:test/test.dart';

/// The content types of a page's files (S93), the one mapping the app
/// serves a page with and the server pictures it with: by the file's
/// extension, in any case.
void main() {
  test(
    'Given a page\'s file "index.html", '
    'when its content type is read, '
    'then it is HTML in UTF-8.',
    () {
      expect(
        contentTypeOf('index.html').toString(),
        'text/html; charset=utf-8',
      );
    },
  );

  test(
    'Given a page\'s style sheet "styles/Site.CSS", '
    'when its content type is read, '
    'then it is CSS in UTF-8.',
    () {
      expect(
        contentTypeOf('styles/Site.CSS').toString(),
        'text/css; charset=utf-8',
      );
    },
  );

  test(
    'Given a page\'s font "fonts/geist.woff2", '
    'when its content type is read, '
    'then it is a WOFF2 font.',
    () {
      expect(contentTypeOf('fonts/geist.woff2').toString(), 'font/woff2');
    },
  );

  test(
    'Given a page\'s file with no extension, "LICENSE", '
    'when its content type is read, '
    'then it is binary.',
    () {
      expect(contentTypeOf('LICENSE').toString(), 'application/octet-stream');
    },
  );
}
