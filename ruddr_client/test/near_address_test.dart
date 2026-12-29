import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/message_words.dart';
import 'package:test/test.dart';

// A bare web address whose name has no dot, a server's on your PC, is a link
// in a message, as one with a dot is.

/// The links [text], a message, draws, in order: each one's words, and the
/// address it opens.
List<(String, String)> linksIn(String text) {
  final links = <(String, String)>[];
  void visit(List<md.Node> nodes) {
    for (final node in nodes.whereType<md.Element>()) {
      if (node.tag == 'a') {
        links.add((node.textContent, node.attributes['href']!));
      } else {
        visit(node.children ?? const []);
      }
    }
  }

  visit(parseMessage(text));
  return links;
}

void main() {
  test("Given a message naming localhost's address with a port, "
      'when it is parsed for its bubble, '
      'then the address is a link to it, its words as written.', () {
    expect(linksIn('It runs at http://localhost:18990/ now.'), [
      ('http://localhost:18990/', 'http://localhost:18990/'),
    ]);
  });

  test("Given a message naming a machine's address over https with no port, "
      'when it is parsed for its bubble, '
      'then the address is a link.', () {
    expect(linksIn('The berth is on https://harbor today'), [
      ('https://harbor', 'https://harbor'),
    ]);
  });

  test('Given a message naming 127.0.0.1 with a port, '
      'when it is parsed for its bubble, '
      'then the address is a link.', () {
    expect(linksIn('It runs at http://127.0.0.1:3000 now.'), [
      ('http://127.0.0.1:3000', 'http://127.0.0.1:3000'),
    ]);
  });

  test('Given a message naming [::1] with a port and a path, '
      'when it is parsed for its bubble, '
      'then the address is a link, its brackets as written.', () {
    expect(linksIn('It runs at http://[::1]:3000/tide now.'), [
      ('http://[::1]:3000/tide', 'http://[::1]:3000/tide'),
    ]);
  });

  test(
    "Given a message naming localhost's address with a path, a question mark and an underscore in it, "
    'when it is parsed for its bubble, '
    'then the whole address is one link.',
    () {
      expect(
        linksIn('See http://localhost:3000/tide_log?berth=4&day=2 first.'),
        [
          (
            'http://localhost:3000/tide_log?berth=4&day=2',
            'http://localhost:3000/tide_log?berth=4&day=2',
          ),
        ],
      );
    },
  );

  test(
    "Given a message whose sentence ends with localhost's address and a dot, "
    'when it is parsed for its bubble, '
    'then the dot stays out of the link.',
    () {
      expect(linksIn('It runs at http://localhost:3000.'), [
        ('http://localhost:3000', 'http://localhost:3000'),
      ]);
    },
  );

  test(
    "Given a message with localhost's address in round brackets before a comma, "
    'when it is parsed for its bubble, '
    'then the bracket and the comma stay out of the link.',
    () {
      expect(linksIn('The demo (http://localhost:3000/tide), then the log.'), [
        ('http://localhost:3000/tide', 'http://localhost:3000/tide'),
      ]);
    },
  );

  test("Given a message with localhost's address before a closing quote, "
      'when it is parsed for its bubble, '
      'then the quote stays out of the link.', () {
    expect(linksIn('It said "open http://localhost:3000/tide" twice.'), [
      ('http://localhost:3000/tide', 'http://localhost:3000/tide'),
    ]);
  });

  test(
    "Given a message with localhost's address in bold and a machine's in italics by underscores, "
    'when it is parsed for its bubble, '
    'then each is a link without its marks.',
    () {
      expect(linksIn('**http://localhost:3000** or _http://harbor:8080_'), [
        ('http://localhost:3000', 'http://localhost:3000'),
        ('http://harbor:8080', 'http://harbor:8080'),
      ]);
    },
  );

  test("Given a message with two of localhost's addresses on one line, "
      'when it is parsed for its bubble, '
      'then each is a link of its own.', () {
    expect(linksIn('http://localhost:3000 and http://localhost:4000/log'), [
      ('http://localhost:3000', 'http://localhost:3000'),
      ('http://localhost:4000/log', 'http://localhost:4000/log'),
    ]);
  });

  test("Given a message with localhost's address in a list's item, "
      'when it is parsed for its bubble, '
      'then the address is a link.', () {
    expect(linksIn('- http://localhost:3000\n- the log'), [
      ('http://localhost:3000', 'http://localhost:3000'),
    ]);
  });

  test("Given a message with localhost's address in a table's cell, "
      'when it is parsed for its bubble, '
      'then the address is a link.', () {
    expect(
      linksIn(
        '| Berth | Where |\n|---|---|\n| 4 | http://localhost:3000 |',
      ),
      [('http://localhost:3000', 'http://localhost:3000')],
    );
  });

  test("Given a message with localhost's address in inline code, "
      'when it is parsed for its bubble, '
      'then it has no link.', () {
    expect(linksIn('Run `curl http://localhost:3000` first.'), isEmpty);
  });

  test("Given a message with localhost's address in a code block, "
      'when it is parsed for its bubble, '
      'then it has no link.', () {
    expect(linksIn('```\ncurl\nhttp://localhost:3000\n```'), isEmpty);
  });

  test(
    "Given a message whose link's words are localhost's address and which opens another, "
    'when it is parsed for its bubble, '
    'then it is one link, to the address it was given.',
    () {
      expect(linksIn('[http://localhost:3000](http://localhost:4000)'), [
        ('http://localhost:3000', 'http://localhost:4000'),
      ]);
    },
  );

  test('Given a message with an address that names a user before a machine, '
      'when it is parsed for its bubble, '
      'then no link is made of the name.', () {
    expect(linksIn('Ask http://quayside:berth@harbor for it.'), isEmpty);
  });

  test("Given an answer still being written, up to an address's scheme, "
      'when it is parsed for its bubble, '
      'then it has no link yet.', () {
    expect(linksIn('It runs at http://'), isEmpty);
  });

  test(
    "Given an answer still being written, up to the colon after localhost's name, "
    'when it is parsed for its bubble, '
    'then the name so far is a link without the colon.',
    () {
      expect(linksIn('It runs at http://localhost:'), [
        ('http://localhost', 'http://localhost'),
      ]);
    },
  );

  test("Given a message with localhost's address and a word after it, "
      "when its line's words are read, "
      'then they are the words as written.', () {
    expect(
      firstLineOf('It runs at http://localhost:3000 now'),
      'It runs at http://localhost:3000 now',
    );
  });
}
