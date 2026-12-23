import 'package:ruddr_server/src/github/whose_move.dart';
import 'package:test/test.dart';

import 'support/pull_shapes.dart';

// Whose move a PR is (S556; github.md, *Whose move*), read from made-up
// timelines in GitHub's shapes: each case of the build notes on someone
// else's PR, then on your own.

const repository = 'harbor-dev/harbor';
const number = 41;

/// Commit [sha] of PR #41 by [author], as git names them, at [at].
Map<String, Object?> commit(String sha, String author, DateTime at) =>
    committedEvent(sha, author: author, at: at, message: 'feat: Moor it');

/// A comment on PR #41 by [who] at [at].
Map<String, Object?> comment(String who, DateTime at) => commentedEvent(
  id: at.millisecondsSinceEpoch,
  who: who,
  at: at,
  body: 'Looks close.',
  repository: repository,
  number: number,
);

/// A review of PR #41 by [who] at [at], in [state], on [on].
Map<String, Object?> review(
  String who,
  DateTime at, {
  required String state,
  required String on,
}) => reviewedEvent(
  id: at.millisecondsSinceEpoch,
  who: who,
  at: at,
  state: state,
  body: '',
  commit: on,
  repository: repository,
  number: number,
);

/// PR #41's tag by [author], whose head is [head], read from [timeline]
/// by [you], [requested] and [teams] asked to review it.
PullMove tagOf(
  List<Map<String, Object?>> timeline, {
  required PullYou you,
  required String author,
  required String head,
  List<String> requested = const [],
  List<String> teams = const [],
  bool draft = false,
}) => moveOf(
  author: author,
  events: eventsOf(timeline),
  you: you,
  requested: requested,
  teams: teams,
  head: head,
  draft: draft,
);

void main() {
  final nine = DateTime.utc(2026, 12, 10, 9);
  final ten = DateTime.utc(2026, 12, 10, 10);
  final eleven = DateTime.utc(2026, 12, 10, 11);

  group(
    'Given you, sam, whose commits git names Sam Reed, '
    'and mira\'s PR #41, its head c2,',
    () {
      final you = PullYou(
        login: 'sam',
        names: ['Sam Reed'],
        emails: ['sam.reed@example.com'],
      );

      test('when you reviewed it at 10:00 and were asked again at 11:00, '
          'then it reads Review requested again, your move, leading it.', () {
        final tag = tagOf(
          [
            review('sam', ten, state: 'commented', on: 'c2'),
            requestedEvent(login: 'sam', by: 'mira', at: eleven),
          ],
          you: you,
          author: 'mira',
          head: 'c2',
          requested: ['sam'],
        );

        expect(tag, (
          words: 'Review requested again',
          onYou: true,
          requestedAgain: true,
        ));
      });

      test('when you\'re asked to review it and haven\'t, '
          'then it reads Review requested, your move.', () {
        final tag = tagOf(
          [requestedEvent(login: 'sam', by: 'mira', at: nine)],
          you: you,
          author: 'mira',
          head: 'c2',
          requested: ['sam'],
        );

        expect(tag, (
          words: 'Review requested',
          onYou: true,
          requestedAgain: false,
        ));
      });

      test('when only the team framework is asked and you haven\'t reviewed, '
          'then it reads Review requested · @framework, your move.', () {
        final tag = tagOf(
          [requestedEvent(team: 'framework', by: 'mira', at: nine)],
          you: you,
          author: 'mira',
          head: 'c2',
          teams: ['framework'],
        );

        expect(tag, (
          words: 'Review requested · @framework',
          onYou: true,
          requestedAgain: false,
        ));
      });

      test('when you reviewed c1 at 10:00 and mira committed c2 at 11:00, '
          'then it reads Updated since your review, your move.', () {
        final tag = tagOf(
          [
            commit('c1', 'Mira Holm', nine),
            review('sam', ten, state: 'changes_requested', on: 'c1'),
            commit('c2', 'Mira Holm', eleven),
          ],
          you: you,
          author: 'mira',
          head: 'c2',
        );

        expect(tag, (
          words: 'Updated since your review',
          onYou: true,
          requestedAgain: false,
        ));
      });

      test(
        'when you reviewed c1 at 10:00 and c2, committed at 09:00, was pushed after it, '
        'then it reads Updated since your review, your move, by the head against your review\'s commit.',
        () {
          final tag = tagOf(
            [
              commit('c2', 'Mira Holm', nine),
              review('sam', ten, state: 'approved', on: 'c1'),
            ],
            you: you,
            author: 'mira',
            head: 'c2',
          );

          expect(tag, (
            words: 'Updated since your review',
            onYou: true,
            requestedAgain: false,
          ));
        },
      );

      test('when you reviewed c2 at 10:00 and mira commented at 11:00, '
          'then it reads Answered since your review, your move.', () {
        final tag = tagOf(
          [
            review('sam', ten, state: 'commented', on: 'c2'),
            comment('mira', eleven),
          ],
          you: you,
          author: 'mira',
          head: 'c2',
        );

        expect(tag, (
          words: 'Answered since your review',
          onYou: true,
          requestedAgain: false,
        ));
      });

      test('when you approved c2 at 10:00 and nothing came since, '
          'then it reads Approved, not your move.', () {
        final tag = tagOf(
          [review('sam', ten, state: 'approved', on: 'c2')],
          you: you,
          author: 'mira',
          head: 'c2',
        );

        expect(tag, (words: 'Approved', onYou: false, requestedAgain: false));
      });

      test('when you asked for changes on c2 at 10:00 and nothing came since, '
          'then it reads Waiting on mira, not your move.', () {
        final tag = tagOf(
          [review('sam', ten, state: 'changes_requested', on: 'c2')],
          you: you,
          author: 'mira',
          head: 'c2',
        );

        expect(tag, (
          words: 'Waiting on mira',
          onYou: false,
          requestedAgain: false,
        ));
      });

      test(
        'when mira force-pushed c2 at 09:00, and you asked for changes at 10:00 on c1, an older head, '
        'then it reads Waiting on mira, not your move, as her push came before your review.',
        () {
          final tag = tagOf(
            [
              commit('c1', 'Mira Holm', nine),
              forcePushedEvent(sha: 'c2', who: 'mira', at: nine),
              review('sam', ten, state: 'changes_requested', on: 'c1'),
            ],
            you: you,
            author: 'mira',
            head: 'c2',
          );

          expect(tag, (
            words: 'Waiting on mira',
            onYou: false,
            requestedAgain: false,
          ));
        },
      );

      test('when you reviewed c1 at 10:00 and committed c2 yourself at 11:00, '
          'then it reads Waiting on mira, your push your last word.', () {
        final tag = tagOf(
          [
            review('sam', ten, state: 'commented', on: 'c1'),
            commit('c2', 'Sam Reed', eleven),
          ],
          you: you,
          author: 'mira',
          head: 'c2',
        );

        expect(tag, (
          words: 'Waiting on mira',
          onYou: false,
          requestedAgain: false,
        ));
      });

      test('when you only commented at 10:00 and mira committed c2 at 11:00, '
          'then it reads Answered since your comment, your move.', () {
        final tag = tagOf(
          [comment('sam', ten), commit('c2', 'Mira Holm', eleven)],
          you: you,
          author: 'mira',
          head: 'c2',
        );

        expect(tag, (
          words: 'Answered since your comment',
          onYou: true,
          requestedAgain: false,
        ));
      });

      test('when you only commented at 10:00 and nothing came since, '
          'then it reads Waiting on mira, not your move.', () {
        final tag = tagOf(
          [commit('c2', 'Mira Holm', nine), comment('sam', ten)],
          you: you,
          author: 'mira',
          head: 'c2',
        );

        expect(tag, (
          words: 'Waiting on mira',
          onYou: false,
          requestedAgain: false,
        ));
      });

      test('when tove reviewed at 10:00 and mira answered at 11:00, '
          'and you never spoke, '
          'then it reads Waiting on tove.', () {
        final tag = tagOf(
          [
            review('tove', ten, state: 'changes_requested', on: 'c2'),
            comment('mira', eleven),
          ],
          you: you,
          author: 'mira',
          head: 'c2',
        );

        expect(tag, (
          words: 'Waiting on tove',
          onYou: false,
          requestedAgain: false,
        ));
      });

      test('when tove commented at 10:00 and mira didn\'t answer, '
          'and you never spoke, '
          'then it reads Waiting on mira.', () {
        final tag = tagOf(
          [comment('tove', ten)],
          you: you,
          author: 'mira',
          head: 'c2',
        );

        expect(tag, (
          words: 'Waiting on mira',
          onYou: false,
          requestedAgain: false,
        ));
      });

      test('when nobody spoke and tove is asked to review it, '
          'then it reads Waiting on tove.', () {
        final tag = tagOf(
          [requestedEvent(login: 'tove', by: 'mira', at: nine)],
          you: you,
          author: 'mira',
          head: 'c2',
          requested: ['tove'],
        );

        expect(tag, (
          words: 'Waiting on tove',
          onYou: false,
          requestedAgain: false,
        ));
      });

      test('when only Copilot\'s reviewer commented and nobody is asked, '
          'then it reads No reviewer, as a bot is never a reviewer.', () {
        final tag = tagOf(
          [comment('copilot-pull-request-reviewer', ten)],
          you: you,
          author: 'mira',
          head: 'c2',
        );

        expect(tag, (
          words: 'No reviewer',
          onYou: false,
          requestedAgain: false,
        ));
      });

      test('when it\'s a draft you\'re asked to review, '
          'then it reads Review requested, never your move.', () {
        final tag = tagOf(
          [requestedEvent(login: 'sam', by: 'mira', at: nine)],
          you: you,
          author: 'mira',
          head: 'c2',
          requested: ['sam'],
          draft: true,
        );

        expect(tag, (
          words: 'Review requested',
          onYou: false,
          requestedAgain: false,
        ));
      });
    },
  );

  group(
    'Given you, sam, whose commits git names Sam Reed, '
    'and your own PR #41, its head c1,',
    () {
      final you = PullYou(
        login: 'sam',
        names: ['Sam Reed'],
        emails: ['sam.reed@example.com'],
      );

      test('when tove asked for changes at 10:00 and you didn\'t push since, '
          'then it reads Changes requested, your move.', () {
        final tag = tagOf(
          [
            commit('c1', 'Sam Reed', nine),
            review('tove', ten, state: 'changes_requested', on: 'c1'),
          ],
          you: you,
          author: 'sam',
          head: 'c1',
        );

        expect(tag, (
          words: 'Changes requested',
          onYou: true,
          requestedAgain: false,
        ));
      });

      test('when tove asked for changes at 10:00, you committed at 11:00, '
          'and tove is asked again, '
          'then it reads Waiting on tove, not your move.', () {
        final tag = tagOf(
          [
            review('tove', ten, state: 'changes_requested', on: 'c0'),
            commit('c1', 'Sam Reed', eleven),
          ],
          you: you,
          author: 'sam',
          head: 'c1',
          requested: ['tove'],
        );

        expect(tag, (
          words: 'Waiting on tove',
          onYou: false,
          requestedAgain: false,
        ));
      });

      test('when tove asked for changes at 10:00 on c0, '
          'and you pushed c1, committed at 09:00, before it, '
          'and tove is asked again, '
          'then it reads Waiting on tove, not your move.', () {
        final tag = tagOf(
          [
            commit('c0', 'Sam Reed', nine),
            review('tove', ten, state: 'changes_requested', on: 'c0'),
            commit('c1', 'Sam Reed', nine),
          ],
          you: you,
          author: 'sam',
          head: 'c1',
          requested: ['tove'],
        );

        expect(tag, (
          words: 'Waiting on tove',
          onYou: false,
          requestedAgain: false,
        ));
      });

      test(
        'when you force-pushed c1 at 09:00, and tove asked for changes at 10:00 on c0, an older head, '
        'then it reads Changes requested, your move, as her review came after your push.',
        () {
          final tag = tagOf(
            [
              commit('c0', 'Sam Reed', nine),
              forcePushedEvent(sha: 'c1', who: 'sam', at: nine),
              review('tove', ten, state: 'changes_requested', on: 'c0'),
            ],
            you: you,
            author: 'sam',
            head: 'c1',
          );

          expect(tag, (
            words: 'Changes requested',
            onYou: true,
            requestedAgain: false,
          ));
        },
      );

      test(
        'when tove asked for changes at 10:00 on c0, and you force-pushed c1 at 11:00, '
        'and tove is asked again, '
        'then it reads Waiting on tove, not your move, as your push answered her review.',
        () {
          final tag = tagOf(
            [
              commit('c0', 'Sam Reed', nine),
              review('tove', ten, state: 'changes_requested', on: 'c0'),
              forcePushedEvent(sha: 'c1', who: 'sam', at: eleven),
            ],
            you: you,
            author: 'sam',
            head: 'c1',
            requested: ['tove'],
          );

          expect(tag, (
            words: 'Waiting on tove',
            onYou: false,
            requestedAgain: false,
          ));
        },
      );

      test('when tove approved it at 10:00, '
          'then it reads Approved · tove, not your move.', () {
        final tag = tagOf(
          [review('tove', ten, state: 'approved', on: 'c1')],
          you: you,
          author: 'sam',
          head: 'c1',
        );

        expect(tag, (
          words: 'Approved · tove',
          onYou: false,
          requestedAgain: false,
        ));
      });

      test('when nobody reviewed it and the team framework is asked, '
          'then it reads Waiting on @framework.', () {
        final tag = tagOf(
          [requestedEvent(team: 'framework', by: 'sam', at: nine)],
          you: you,
          author: 'sam',
          head: 'c1',
          teams: ['framework'],
        );

        expect(tag, (
          words: 'Waiting on @framework',
          onYou: false,
          requestedAgain: false,
        ));
      });

      test('when nobody reviewed it and nobody is asked, '
          'then it reads No reviewer.', () {
        final tag = tagOf([], you: you, author: 'sam', head: 'c1');

        expect(tag, (
          words: 'No reviewer',
          onYou: false,
          requestedAgain: false,
        ));
      });
    },
  );

  test(
    'Given your login unknown, as GitHub hasn\'t told it, your commits named Sam Reed by git, '
    'and mira\'s PR #41, its head c2, '
    'when only the team framework is asked and nobody reviewed it, '
    'then it reads Review requested · @framework, not your move.',
    () {
      final tag = tagOf(
        [requestedEvent(team: 'framework', by: 'mira', at: nine)],
        you: PullYou(login: null, names: ['Sam Reed']),
        author: 'mira',
        head: 'c2',
        teams: ['framework'],
      );

      expect(tag, (
        words: 'Review requested · @framework',
        onYou: false,
        requestedAgain: false,
      ));
    },
  );
}
