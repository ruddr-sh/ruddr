import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/subscriptions.dart';

/// Claude's subscriptions kept (S203; subscriptions.md, One setup): Main,
/// the stored login, with no row, and each other one by its name and
/// token, checked as it's added, its end a year on; never its token in a
/// log.
void main() {
  final added = DateTime.utc(2026, 11, 25, 8);
  const token = 'sk-ant-oat01-second-made-up';

  withServerpod('Claude\'s subscriptions kept', (builder, _) {
    group(
      'Given none kept besides Main, and a check that takes every token,',
      () {
        late Subscriptions subscriptions;
        late List<String> log;

        setUp(() async {
          log = [];
          subscriptions = await keptSubscriptions(
            builder,
            check: (_) async => const TokenCheck(),
            log: log,
            now: () => added,
          );
        });

        group('when Second is added at 08:00 with its token,', () {
          setUp(() async {
            await subscriptions.add('Second', token);
          });

          test(
            'then it\'s kept as Second, its token\'s end a year after it was added.',
            () {
              expect(
                [
                  for (final row in subscriptions.all)
                    (row.name, row.addedAt, row.tokenEndsAt),
                ],
                [('Second', added, DateTime.utc(2027, 11, 25, 8))],
              );
            },
          );

          test('then the store read again holds it with its token.', () async {
            final again = await keptAgain(builder);

            expect(
              [for (final row in again.all) (row.name, row.token)],
              [('Second', token)],
            );
          });

          test('then its log names it, never its token.', () {
            expect(
              (
                log.any((line) => line.contains('Second')),
                log.any((line) => line.contains(token)),
              ),
              (true, false),
            );
          });
        });

        test(
          'when Main is added, '
          'then it\'s refused, as Main is the stored login\'s, and none is kept.',
          () async {
            final added = subscriptions.add('main', token);

            await expectLater(
              added,
              throwsA(
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.invalid,
                ),
              ),
            );
            expect(subscriptions.all, isEmpty);
          },
        );
      },
    );

    group(
      'Given Second kept, and a check that takes every token,',
      () {
        late Subscriptions subscriptions;

        setUp(() async {
          subscriptions = await keptSubscriptions(
            builder,
            check: (_) async => const TokenCheck(),
            now: () => added,
          );
          await subscriptions.add('Second', token);
        });

        test(
          'when another is added as "second", '
          'then it\'s refused as taken, and Second alone is kept.',
          () async {
            final again = subscriptions.add('second', 'another-token');

            await expectLater(
              again,
              throwsA(
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  'there is a subscription named second already',
                ),
              ),
            );
            expect(
              [for (final row in subscriptions.all) row.name],
              [
                'Second',
              ],
            );
          },
        );

        test(
          'when it\'s removed, '
          'then none is kept, in the store or as the database is read again, and its row holds its token no more.',
          () async {
            final id = subscriptions.all.single.id!;

            await subscriptions.remove(id);

            expect(
              [
                subscriptions.all,
                (await keptAgain(builder)).all,
                (await ClaudeSubscription.db.findById(
                  builder.build(),
                  id,
                ))?.token,
              ],
              [isEmpty, isEmpty, isEmpty],
            );
          },
        );

        test(
          'when it\'s removed and Third added, '
          'then Third\'s id is none Second had, and Second\'s names none.',
          () async {
            final second = subscriptions.all.single.id!;

            await subscriptions.remove(second);
            final third = await subscriptions.add('Third', 'third-token');

            expect(
              [third.id, subscriptions.byId(second)],
              [isNot(second), isNull],
            );
          },
        );

        test(
          'when it\'s removed and Second added again, '
          'then Second is kept, its name free again.',
          () async {
            await subscriptions.remove(subscriptions.all.single.id!);

            await subscriptions.add('Second', 'another-token');

            expect(
              [for (final row in subscriptions.all) row.name],
              ['Second'],
            );
          },
        );
      },
    );

    group(
      'Given a check whose Claude takes every token, its turn reporting the account\'s week 64% used until Dec 1 at 06:00,',
      () {
        late Subscriptions subscriptions;
        final weekEnds = DateTime.utc(2026, 12, 1, 6);

        setUp(() async {
          final accounts = checkReportingWeek(
            usedPercent: 64,
            weekEnds: weekEnds,
            now: () => added,
          );
          subscriptions = await keptSubscriptions(
            builder,
            check: accounts.checkClaudeToken,
            now: () => added,
          );
        });

        group('when Second is added at 08:00 with its token,', () {
          late ClaudeSubscription second;

          setUp(() async {
            second = await subscriptions.add('Second', token);
          });

          test(
            'then its reading is its turn\'s week, 64% used until Dec 1 at 06:00, read at 08:00.',
            () {
              final reading = subscriptions.addedReading(second.id!);

              expect(
                [
                  reading?.at,
                  [
                    for (final window in reading?.windows ?? <UsageWindow>[])
                      (
                        window.kind,
                        window.usedPercent,
                        window.resetsAt,
                        window.readAt,
                      ),
                  ],
                ],
                [
                  added,
                  [(UsageWindowKind.week, 64.0, weekEnds, added)],
                ],
              );
            },
          );

          test(
            'then the store read again, as a server starting again reads it, holds the same reading.',
            () async {
              final again = await keptAgain(builder);

              final reading = again.addedReading(second.id!);

              expect(
                [
                  reading?.at,
                  [
                    for (final window in reading?.windows ?? <UsageWindow>[])
                      (window.kind, window.usedPercent, window.resetsAt),
                  ],
                ],
                [
                  added,
                  [(UsageWindowKind.week, 64.0, weekEnds)],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a check whose Claude refuses every token as 401, its words echoing the token it was given,',
      () {
        late Subscriptions subscriptions;
        late List<String> log;

        setUp(() async {
          log = [];
          final accounts = checkRefusing(401, log: log);
          subscriptions = await keptSubscriptions(
            builder,
            check: accounts.checkClaudeToken,
            log: log,
          );
        });

        group('when Second is added with its token,', () {
          Object? refused;

          setUp(() async {
            refused = null;
            try {
              await subscriptions.add('Second', token);
            } on AgentException catch (error) {
              refused = error.message;
            }
          });

          test(
            'then it\'s refused with the status alone, and none is kept.',
            () {
              expect(
                [refused, subscriptions.all],
                ['Claude refused the token (401)', isEmpty],
              );
            },
          );

          test('then no log line holds the token.', () {
            expect(log.where((line) => line.contains(token)), isEmpty);
          });
        });
      },
    );

    group(
      'Given Second kept with no reading, as one added at 08:00 before its add read its week, '
      'and a check whose Claude takes every token, its turn reporting the account\'s week 64% used until Dec 1 at 06:00,',
      () {
        final started = DateTime.utc(2026, 11, 25, 9);
        final weekEnds = DateTime.utc(2026, 12, 1, 6);
        late ClaudeSubscription second;
        late Future<TokenCheck> Function(String token) check;
        late List<String> checked;

        setUp(() async {
          final before = await keptSubscriptions(builder, now: () => added);
          second = await before.add('Second', token);
          final accounts = checkReportingWeek(
            usedPercent: 64,
            weekEnds: weekEnds,
            now: () => started,
          );
          checked = [];
          check = (given) {
            checked.add(given);
            return accounts.checkClaudeToken(given);
          };
        });

        group('when the server starts again at 09:00,', () {
          late Subscriptions again;
          late bool told;

          setUp(() async {
            again = await keptAgain(builder, check: check, now: () => started);
            final change = again.changes.first.then((_) => true);
            await again.readUnread();
            told = await change.timeout(
              hangAfter,
              onTimeout: () => false,
            );
          });

          test(
            'then its reading is its turn\'s week, 64% used until Dec 1 at 06:00, read at 09:00.',
            () {
              final reading = again.addedReading(second.id!);

              expect(
                [
                  reading?.at,
                  [
                    for (final window in reading?.windows ?? <UsageWindow>[])
                      (window.kind, window.usedPercent, window.resetsAt),
                  ],
                ],
                [
                  started,
                  [(UsageWindowKind.week, 64.0, weekEnds)],
                ],
              );
            },
          );

          test('then its turn ran once, under its own token.', () {
            expect(checked, [token]);
          });

          test('then a change is told, for Providers to show it.', () {
            expect(told, isTrue);
          });
        });

        test(
          'when the server starts again at 09:00 and once more after, '
          'then the later start runs no turn, and holds 09:00\'s reading.',
          () async {
            final first = await keptAgain(
              builder,
              check: check,
              now: () => started,
            );
            await first.readUnread();
            checked.clear();

            final later = await keptAgain(builder, check: check);
            await later.readUnread();

            expect(
              [checked, later.addedReading(second.id!)?.at],
              [isEmpty, started],
            );
          },
        );
      },
    );

    group(
      'Given Second kept, its add\'s read done at 08:00 with no windows reported, '
      'and a check whose Claude would report its week,',
      () {
        late ClaudeSubscription second;
        late Future<TokenCheck> Function(String token) check;
        late List<String> checked;

        setUp(() async {
          await keptSubscriptions(builder);
          second = await ClaudeSubscription.db.insertRow(
            builder.build(),
            ClaudeSubscription(
              name: 'Second',
              token: token,
              addedAt: added,
              tokenEndsAt: added.add(Subscriptions.tokenLasts),
              readAt: added,
            ),
          );
          final accounts = checkReportingWeek(
            usedPercent: 64,
            weekEnds: DateTime.utc(2026, 12, 1, 6),
          );
          checked = [];
          check = (given) {
            checked.add(given);
            return accounts.checkClaudeToken(given);
          };
        });

        test(
          'when the server starts again, '
          'then no turn runs, and its reading stays none.',
          () async {
            final again = await keptAgain(builder, check: check);

            await again.readUnread();

            expect(
              [checked, again.addedReading(second.id!)],
              [isEmpty, isNull],
            );
          },
        );
      },
    );

    group(
      'Given Second kept with no reading, as one added at 08:00 before its add read its week, '
      'and a check whose Claude refuses every token as 401, its words echoing the token it was given,',
      () {
        final started = DateTime.utc(2026, 11, 25, 9);
        late ClaudeSubscription second;

        setUp(() async {
          final before = await keptSubscriptions(builder, now: () => added);
          second = await before.add('Second', token);
        });

        group('when the server starts again at 09:00,', () {
          late Subscriptions again;
          late List<String> log;

          setUp(() async {
            log = [];
            final accounts = checkRefusing(401, log: log);
            again = await keptAgain(
              builder,
              check: accounts.checkClaudeToken,
              log: log,
              now: () => started,
            );
            await again.readUnread();
          });

          test(
            'then it stays kept, its row marked read at 09:00 with no windows, so no later start reads it.',
            () async {
              final row = await ClaudeSubscription.db.findById(
                builder.build(),
                second.id!,
              );

              expect(
                [
                  [for (final each in again.all) each.name],
                  row?.readAt,
                  row?.windows,
                ],
                [
                  ['Second'],
                  started,
                  isNull,
                ],
              );
            },
          );

          test('then its log names the refusal\'s 401, never the token.', () {
            expect(
              (
                log.any((line) => line.contains('refused (401)')),
                log.any((line) => line.contains(token)),
              ),
              (true, false),
            );
          });
        });
      },
    );

    group(
      'Given none kept besides Main, and a check that takes every token, as plans are kept (S222),',
      () {
        late Subscriptions subscriptions;

        setUp(() async {
          subscriptions = await keptSubscriptions(
            builder,
            check: (_) async => const TokenCheck(),
            now: () => added,
          );
        });

        test(
          'when Second is added on Max, '
          'then the store read again holds it on Max.',
          () async {
            await subscriptions.add(
              'Second',
              token,
              plan: SubscriptionPlan.max,
            );
            final again = await keptAgain(builder);

            expect(
              [for (final row in again.all) (row.name, row.plan)],
              [('Second', SubscriptionPlan.max)],
            );
          },
        );

        test(
          'when Second is added with no plan, as an app from before S222 adds one, '
          'then it\'s kept with its plan unset, never guessed.',
          () async {
            await subscriptions.add('Second', token);
            final again = await keptAgain(builder);

            expect(
              [for (final row in again.all) (row.name, row.plan)],
              [('Second', null)],
            );
          },
        );

        test(
          'when Second is added on Pro and its row then sets Max, '
          'then the store read again holds it on Max.',
          () async {
            final second = await subscriptions.add(
              'Second',
              token,
              plan: SubscriptionPlan.pro,
            );
            await subscriptions.setPlan(second.id!, SubscriptionPlan.max);
            final again = await keptAgain(builder);

            expect(
              [for (final row in again.all) (row.name, row.plan)],
              [('Second', SubscriptionPlan.max)],
            );
          },
        );

        test(
          'when Second is added on a plan the server doesn\'t know, as a newer app may name one, '
          'then it\'s kept with its plan unset.',
          () async {
            await subscriptions.add(
              'Second',
              token,
              plan: SubscriptionPlan.unknown,
            );
            final again = await keptAgain(builder);

            expect(
              [for (final row in again.all) (row.name, row.plan)],
              [('Second', null)],
            );
          },
        );

        test(
          'when Second is added on Pro and its row then sets a plan the server doesn\'t know, '
          'then that is refused as invalid, and the store read again holds it on Pro.',
          () async {
            final second = await subscriptions.add(
              'Second',
              token,
              plan: SubscriptionPlan.pro,
            );
            final refused = await subscriptions
                .setPlan(second.id!, SubscriptionPlan.unknown)
                .then<AgentErrorKind?>(
                  (_) => null,
                  onError: (Object error) => (error as AgentException).kind,
                );
            final again = await keptAgain(builder);

            expect(
              [refused, for (final row in again.all) (row.name, row.plan)],
              [AgentErrorKind.invalid, ('Second', SubscriptionPlan.pro)],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
