import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/message_words.dart';
import 'package:test/test.dart';

// An issue's or a pull request's number in words said on GitHub is a link to it, as
// GitHub draws it (A770).

/// The links [text] draws, said on GitHub in [repository], or in a chat for none, in
/// order: each one's words, and the address it opens.
List<(String, String)> linksIn(String text, {required String? repository}) {
  final links = <(String, String)>[];
  void visit(List<md.Node> nodes) {
    for (final node in nodes.whereType<md.Element>()) {
      if (node.tag == 'a') {
        links.add((node.textContent, node.attributes['href']!));
      }
      visit(node.children ?? const []);
    }
  }

  visit(parseMessage(text, repository: repository));
  return links;
}

void main() {
  test("Given a pull request's description on GitHub in atlas/harbor, "
      'when it says "Fixes #12.", '
      'then #12 alone is a link, to that repository\'s.', () {
    expect(linksIn('Fixes #12.', repository: 'atlas/harbor'), [
      ('#12', 'https://github.com/atlas/harbor/issues/12'),
    ]);
  });

  test("Given a comment on GitHub in atlas/harbor, "
      'when it names two numbers in brackets, "(#12, #15)", '
      'then each is a link of its own.', () {
    expect(linksIn('Both (#12, #15) stay.', repository: 'atlas/harbor'), [
      ('#12', 'https://github.com/atlas/harbor/issues/12'),
      ('#15', 'https://github.com/atlas/harbor/issues/15'),
    ]);
  });

  test('Given a comment on GitHub in atlas/harbor, '
      "when it names another repository's number, tide/berth_log#7, "
      'then the whole of it is a link, to that one\'s.', () {
    expect(linksIn('See tide/berth_log#7 first', repository: 'atlas/harbor'), [
      ('tide/berth_log#7', 'https://github.com/tide/berth_log/issues/7'),
    ]);
  });

  test('Given a comment on GitHub in atlas/harbor, '
      'when it holds #12 in code, in a line and in a block, '
      'then neither is a link.', () {
    expect(
      linksIn('It reads `#12` as\n\n```\n#12\n```', repository: 'atlas/harbor'),
      isEmpty,
    );
  });

  test("Given a comment on GitHub in atlas/harbor, "
      "when #12 stands in a link's own words, "
      'then the link is its own alone, its words as written.', () {
    expect(
      linksIn(
        '[the berth of #12](https://tide.example/berth)',
        repository: 'atlas/harbor',
      ),
      [('the berth of #12', 'https://tide.example/berth')],
    );
  });

  test('Given a comment on GitHub in atlas/harbor, '
      'when a number comes after a letter, "berth#12", or goes on as a word, "#12th", '
      'then neither is a link.', () {
    expect(linksIn('berth#12 is #12th', repository: 'atlas/harbor'), isEmpty);
  });

  test('Given a comment on GitHub in atlas/harbor, '
      "when it holds an address that ends in #12, "
      'then the address is the one link.', () {
    expect(
      linksIn('https://tide.example/berth/#12', repository: 'atlas/harbor'),
      [('https://tide.example/berth/#12', 'https://tide.example/berth/#12')],
    );
  });

  test("Given an agent's message in a chat, "
      'when it says "Fixes #12.", '
      'then it has no link.', () {
    expect(linksIn('Fixes #12.', repository: null), isEmpty);
  });

  test('Given a comment on GitHub in atlas/harbor, '
      "when a number stands against a word of another script's letters, \"café#12\" or \"#12é\", "
      'then neither is a link.', () {
    expect(linksIn('café#12 and #12é', repository: 'atlas/harbor'), isEmpty);
  });

  test("Given a commit's message on GitHub in atlas/harbor, "
      'when it names #12 plainly, and #15 between backticks, on a line and over two, '
      'then #12 alone is a link.', () {
    const message =
        'Closes #12.\n\nIt reads `#15` and ``berth\n#15`` as before.';

    expect(
      [
        for (final (:start, :end, link: _) in gitHubNumbersIn(
          message,
          'atlas/harbor',
        ))
          (start, message.substring(start, end)),
      ],
      [(7, '#12')],
    );
  });
}
