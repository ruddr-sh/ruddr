import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A review's code (S116; review.md, Built in Ruddr; SPEC §27, D15): each
/// file's tokens at both ends, as the app's highlight kinds, and each
/// change's enclosing symbol, from its language's server, through the
/// abstract LSP; definition and hover asked per position. Here the
/// language is sled, served by the tests' fake server.
void main() {
  withServerpod('A review\'s code', (sessionBuilder, _) {
    /// lib/sled.sled: "brake" calls "slow", which returns [returned].
    String sledReturning(String returned) =>
        'fn brake(speed) {\n'
        '  return slow(speed)\n'
        '}\n'
        'fn slow(grip) {\n'
        '  return $returned\n'
        '}\n';

    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes "slow" in lib/sled.sled return "bled" rather than 1, and adds a line to README.md, sled served by the fake server,',
      () {
        late Directory scratch;
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          final repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/sled.sled': sledReturning('1'),
              'README.md': 'Sled\n',
            },
          );
          await commitChanges(
            repository,
            'feat: Bleed the brakes',
            branch: 'bleed',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/sled.sled': sledReturning('"bled"'),
              'README.md': 'Sled\nIt bleeds.\n',
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        group('when the app reads it, and its code is told,', () {
          late ReviewView view;
          late List<ReviewCode> codes;

          setUpAll(() async {
            final events = await world.reviewViewing(pageId);
            await until(
              () => events.any((event) => event.kind == ReviewEventKind.code),
            );
            view = events.first.view!;
            codes = [
              for (final event in events)
                if (event.kind == ReviewEventKind.code) event.code!,
            ];
          });

          test(
            'then lib/sled.sled\'s code alone is told, at the review\'s base and head, README.md having no language.',
            () {
              expect(
                [for (final code in codes) (code.path, code.base, code.head)],
                [('lib/sled.sled', view.base, view.head)],
              );
            },
          );

          test(
            'then its changed line\'s tokens come at both ends, by its numbers there, as the app\'s highlight kinds.',
            () {
              final code = codes.single;

              expect(
                [
                  [
                    for (final token in code.oldTokens)
                      if (token.line == 5)
                        (token.start, token.length, token.kind),
                  ],
                  [
                    for (final token in code.newTokens)
                      if (token.line == 5)
                        (token.start, token.length, token.kind),
                  ],
                ],
                [
                  [
                    (2, 6, ReviewTokenKind.keyword),
                    (9, 1, ReviewTokenKind.number),
                  ],
                  [
                    (2, 6, ReviewTokenKind.keyword),
                    (9, 6, ReviewTokenKind.string),
                  ],
                ],
              );
            },
          );

          test(
            'then its tokens are of the lines its change shows alone, 2 to 6, "brake"\'s first line left out.',
            () {
              final code = codes.single;

              expect(
                {
                  for (final token in [...code.oldTokens, ...code.newTokens])
                    token.line,
                },
                {2, 4, 5},
              );
            },
          );

          test('then its change\'s enclosing symbol is "slow".', () {
            final change = view.files
                .singleWhere((file) => file.path == 'lib/sled.sled')
                .changes
                .single;

            expect(codes.single.symbols, {change.id: 'slow'});
          });
        });

        test(
          'when the app asks where "slow", called in "brake" at the head, is defined, '
          'then it is "slow"\'s name in lib/sled.sled at the head, with its line.',
          () async {
            final places = await world.reviews.definition(
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              2,
              10,
            );

            expect(
              [
                for (final place in places)
                  (
                    place.path,
                    place.side,
                    place.line,
                    place.start,
                    place.length,
                    place.text,
                  ),
              ],
              [
                (
                  'lib/sled.sled',
                  ReviewSide.head,
                  4,
                  3,
                  4,
                  'fn slow(grip) {',
                ),
              ],
            );
          },
        );

        test(
          'when the app asks where "slow", called in "brake" at the base, is defined, '
          'then it is "slow"\'s name in lib/sled.sled at the base.',
          () async {
            final places = await world.reviews.definition(
              pageId,
              'lib/sled.sled',
              ReviewSide.base,
              2,
              10,
            );

            expect(
              [
                for (final place in places)
                  (place.path, place.side, place.line, place.start),
              ],
              [('lib/sled.sled', ReviewSide.base, 4, 3)],
            );
          },
        );

        test(
          'when the app asks for a hover on "slow"\'s call at the head, '
          'then it is the server\'s Markdown.',
          () async {
            final hover = await world.reviews.hover(
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              2,
              10,
            );

            expect(hover, '```sled\nfn slow\n```');
          },
        );

        test(
          'when the app asks where something in README.md is defined, '
          'then nothing is, as it has no language.',
          () async {
            final places = await world.reviews.definition(
              pageId,
              'README.md',
              ReviewSide.head,
              2,
              3,
            );

            expect(places, isEmpty);
          },
        );
      },
    );

    group(
      'Given the review of the branch "flip", whose first commit makes "slow" in lib/sled.sled return "first" rather than 1, and its second 2, sled served by the fake server, a device following it with its code told,',
      () {
        late DecisionWorld world;
        late String repository;
        late String first;
        late int pageId;
        late List<ReviewEvent> following;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          repository = await gitRepository(name: 'sled');
          String slowReturning(String returned) =>
              'fn slow(grip) {\n  return $returned\n}\n';
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.sled': slowReturning('1')},
          );
          first = await commitChanges(
            repository,
            'feat: Say first',
            branch: 'flip',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/sled.sled': slowReturning('"first"')},
          );
          await commitChanges(
            repository,
            'feat: Say 2',
            branch: 'flip',
            at: '2026-11-15T10:00:00Z',
            files: {'lib/sled.sled': slowReturning('2')},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          following = await world.reviewViewing(pageId);
          await until(
            () => following.any((event) => event.kind == ReviewEventKind.code),
            within: const Duration(seconds: 30),
          );
        });

        group(
          'when main takes its first commit, the review read again from it, and a second device opens it,',
          () {
            late ReviewView moved;
            late ReviewCode toldFollowing;
            late ReviewEvent opened;
            late ReviewCode toldOpened;

            setUpAll(() async {
              await gitIn(repository, ['branch', '-f', 'main', first]);
              await until(
                () => following.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.base == first,
                ),
                within: const Duration(seconds: 30),
              );
              final at = following.indexWhere(
                (event) => event.kind == ReviewEventKind.head,
              );
              moved = following[at].view!;
              await until(
                () => following
                    .skip(at)
                    .any((event) => event.kind == ReviewEventKind.code),
                within: const Duration(seconds: 30),
              );
              toldFollowing = following
                  .skip(at)
                  .firstWhere((event) => event.kind == ReviewEventKind.code)
                  .code!;
              final second = await world.reviewViewing(pageId);
              await until(
                () => second.any((event) => event.kind == ReviewEventKind.code),
                within: const Duration(seconds: 30),
              );
              opened = second.first;
              toldOpened = second
                  .firstWhere((event) => event.kind == ReviewEventKind.code)
                  .code!;
            });

            test(
              'then the device following it is told its code again, read at the new base, its line 2 returning "first", a string, and its change\'s symbol by the change\'s id now.',
              () {
                expect(
                  [
                    toldFollowing.base,
                    [
                      for (final token in toldFollowing.oldTokens)
                        if (token.line == 2)
                          (token.start, token.length, token.kind),
                    ],
                    toldFollowing.symbols,
                  ],
                  [
                    first,
                    [
                      (2, 6, ReviewTokenKind.keyword),
                      (9, 7, ReviewTokenKind.string),
                    ],
                    {moved.files.single.changes.single.id: 'slow'},
                  ],
                );
              },
            );

            test(
              'then the second device, its snapshot from the new base, is told the code read from it.',
              () {
                expect(
                  [
                    opened.view!.base,
                    [
                      for (final token in toldOpened.oldTokens)
                        if (token.line == 2)
                          (token.start, token.length, token.kind),
                    ],
                    toldOpened.symbols,
                  ],
                  [
                    first,
                    [
                      (2, 6, ReviewTokenKind.keyword),
                      (9, 7, ReviewTokenKind.string),
                    ],
                    {opened.view!.files.single.changes.single.id: 'slow'},
                  ],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
