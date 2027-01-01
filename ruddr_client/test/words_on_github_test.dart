import 'package:ruddr_client/words_on_github.dart';
import 'package:test/test.dart';

/// Whose words on GitHub a picture stands in (S1037), by their page there, as a
/// call names them, and where GitHub's API has them.
void main() {
  const on = 'https://github.com/harbor-dev/harbor';

  /// Where the API has the words at [url]; null for none.
  String? pathAt(String url) => GitHubWords.at(url)?.path;

  test(
    'Given the page of an issue, '
    'when its words are asked for, '
    'then they are those the issue opens with.',
    () {
      expect(pathAt('$on/issues/7'), '/repos/harbor-dev/harbor/issues/7');
    },
  );

  test(
    'Given the page of a PR, '
    'when its words are asked for, '
    'then they are those the PR opens with, which GitHub keeps as an issue\'s.',
    () {
      expect(pathAt('$on/pull/12'), '/repos/harbor-dev/harbor/issues/12');
    },
  );

  test(
    'Given the page of a comment in a PR\'s Conversation, '
    'when its words are asked for, '
    'then they are that comment\'s.',
    () {
      expect(
        pathAt('$on/pull/12#issuecomment-701'),
        '/repos/harbor-dev/harbor/issues/comments/701',
      );
    },
  );

  test(
    'Given the page of a review, '
    'when its words are asked for, '
    'then they are that review\'s, of its PR.',
    () {
      expect(
        pathAt('$on/pull/12#pullrequestreview-801'),
        '/repos/harbor-dev/harbor/pulls/12/reviews/801',
      );
    },
  );

  test(
    'Given the page of a comment on a PR\'s lines, '
    'when its words are asked for, '
    'then they are that comment\'s.',
    () {
      expect(
        pathAt('$on/pull/12#discussion_r901'),
        '/repos/harbor-dev/harbor/pulls/comments/901',
      );
    },
  );

  test(
    'Given the page of a PR\'s merge in its Conversation, '
    'when its words are asked for, '
    'then there are none.',
    () {
      expect(GitHubWords.at('$on/pull/12#event-55'), isNull);
    },
  );

  test(
    'Given an issue\'s page on another site, '
    'when its words are asked for, '
    'then there are none.',
    () {
      expect(
        GitHubWords.at('https://example.com/harbor-dev/harbor/issues/7'),
        isNull,
      );
    },
  );

  test(
    'Given a review\'s words, '
    'when a call names them and the server reads it, '
    'then they are the same words.',
    () {
      const words = GitHubWords.review('harbor-dev/harbor', 12, 801);

      expect(GitHubWords.of(words.toQuery())?.path, words.path);
    },
  );

  test(
    'Given a call that names a repository out of its folder, `../harbor`, '
    'when the server reads it, '
    'then it names no words.',
    () {
      const words = GitHubWords.opening('../harbor', 7);

      expect(GitHubWords.of(words.toQuery()), isNull);
    },
  );

  test(
    'Given a call that names a comment\'s words with no id, '
    'when the server reads it, '
    'then it names no words.',
    () {
      final query = const GitHubWords.comment(
        'harbor-dev/harbor',
        7,
        701,
      ).toQuery()..remove('words');

      expect(GitHubWords.of(query), isNull);
    },
  );
}
