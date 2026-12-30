import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/machine/usage_reading.dart';
import 'package:test/test.dart';

import '../chats/support/held_sessions.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/given_accounts.dart';
import 'support/subscriptions.dart';

/// Claude's subscriptions kept (S203; subscriptions.md, One setup): Main,
/// the stored login, with no row, and each other one by its name and
/// token, checked as it's added, its end a year on; never its token in a
/// log. Each one's newest windows are kept with its record, Main's on its
/// own one (S315), and nothing older replaces them.
void main() {
  final added = DateTime.utc(2026, 11, 25, 8);
  final weekResets = DateTime.utc(2026, 12, 9, 8);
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
                (await AgentSubscription.db.findById(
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
      'Given a server starting, none kept besides Main, and the database\'s answer to its read of them on its way,',
      () {
        late HeldSessions sessions;
        late Subscriptions subscriptions;
        late Future<void> starting;

        setUp(() async {
          await keptSubscriptions(builder);
          sessions = HeldSessions(builder)
            ..hold(picks: () => true, answers: true);
          subscriptions = Subscriptions(withSession: sessions.call);
          addTearDown(subscriptions.close);
          starting = subscriptions.start();
          await sessions.held;
        });

        test(
          'when Second is added, and that answer comes once the add went as far as it can, '
          'then Second is kept (L576).',
          () async {
            final adding = subscriptions.add('Second', token);
            await pumpEventQueue();
            await until(
              () => sessions.running == 1,
              what: 'the read\'s answer alone to be on its way',
            );
            sessions.release();
            await untilDone(starting, 'the server\'s read');
            await untilDone(adding, 'the add');

            expect([for (final row in subscriptions.all) row.name], ['Second']);
          },
        );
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
            check: (token) => accounts.checkToken(AgentKind.claude, token),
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
                ["Claude didn't accept the token (401)", isEmpty],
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

    group(
      'Given Second kept, its windows kept as read at 10:25, its week 30% used,',
      () {
        late Subscriptions subscriptions;
        late int second;

        setUp(() async {
          subscriptions = await keptSubscriptions(builder, now: () => added);
          second = (await subscriptions.add('Second', token)).id!;
          await subscriptions.keepWindows(
            AgentKind.claude,
            second,
            UsageReading(DateTime.utc(2026, 12, 3, 10, 25), [
              weekWindow(used: 30, resetsAt: weekResets),
            ]),
          );
        });

        test(
          'when windows read at 10:10, its week 20% used, are kept for it, '
          'then the store read again holds those read at 10:25.',
          () async {
            await subscriptions.keepWindows(
              AgentKind.claude,
              second,
              UsageReading(DateTime.utc(2026, 12, 3, 10, 10), [
                weekWindow(used: 20, resetsAt: weekResets),
              ]),
            );
            final kept = (await keptAgain(
              builder,
            )).windowsOf(AgentKind.claude, second)!;

            expect(
              [kept.at, for (final window in kept.windows) window.usedPercent],
              [DateTime.utc(2026, 12, 3, 10, 25), 30.0],
            );
          },
        );
      },
    );

    group(
      'Given Main\'s windows kept as read at 10:00, its week 40% used,',
      () {
        late Subscriptions subscriptions;

        setUp(() async {
          subscriptions = await keptSubscriptions(builder, now: () => added);
          await subscriptions.keepWindows(
            AgentKind.claude,
            null,
            UsageReading(DateTime.utc(2026, 12, 3, 10), [
              weekWindow(used: 40, resetsAt: weekResets),
            ]),
          );
        });

        test(
          'when windows read at 10:20, its week 54% used, are kept for Main, '
          'then the store read again holds those, on Main\'s one record.',
          () async {
            await subscriptions.keepWindows(
              AgentKind.claude,
              null,
              UsageReading(DateTime.utc(2026, 12, 3, 10, 20), [
                weekWindow(used: 54, resetsAt: weekResets),
              ]),
            );
            final kept = (await keptAgain(
              builder,
            )).windowsOf(AgentKind.claude, null)!;
            final records = await MainReading.db.count(builder.build());

            expect(
              [
                kept.at,
                for (final window in kept.windows) window.usedPercent,
                records,
              ],
              [DateTime.utc(2026, 12, 3, 10, 20), 54.0, 1],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
