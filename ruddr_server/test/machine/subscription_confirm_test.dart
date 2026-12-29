import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/machine/usage_reading.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/given_accounts.dart';
import 'support/subscriptions.dart';

/// A subscription added while Claude is slow to answer its token's check
/// (S779; subscriptions.md, Add a subscription): Add is answered while the
/// app still listens, with what became of it. One Claude hasn't answered
/// about is kept unconfirmed and asked about on, until Claude takes its
/// token, or refuses it by its own 401 or 403, which alone lets it go.
void main() {
  final added = DateTime.utc(2026, 12, 25, 18);
  const token = 'sk-ant-oat01-second-made-up';

  withServerpod(
    'Subscriptions Claude confirms late',
    (builder, _) {
      late FakeClock clock;
      late HeldClaude claude;
      late List<String> log;
      late Subscriptions subscriptions;

      /// The subscriptions kept besides Main, none before them, with [claude]
      /// asked on [clock].
      Future<void> start() async {
        clock = FakeClock(added);
        claude = HeldClaude();
        log = [];
        subscriptions = await keptSubscriptions(
          builder,
          check: claude.check,
          log: log,
          now: clock.now,
          timer: clock.timer,
        );
      }

      /// Adds Second, Claude not answering within the time Add waits: what
      /// Add gave.
      Future<AgentSubscription> addUnanswered() async {
        final adding = subscriptions.add('Second', token);
        await claude.untilAsked();
        clock.moveTo(added.add(Subscriptions.answersWithin));
        return untilDone(adding, 'the add');
      }

      /// Each subscription the store holds as it's read again, by its name and
      /// since when it's unconfirmed.
      Future<List<(String, DateTime?)>> storeHolds() async => [
        for (final row in (await keptAgain(builder)).all)
          (row.name, row.unconfirmedSince),
      ];

      group(
        'Given none kept besides Main, and a Claude slow to answer,',
        () {
          setUp(start);

          test(
            'when Second is added, and Claude takes its token after 1 s, '
            'then it\'s kept, confirmed.',
            () async {
              final adding = subscriptions.add('Second', token);
              await claude.untilAsked();
              clock.moveTo(added.add(const Duration(seconds: 1)));
              claude.answers(const TokenCheck());
              final kept = await untilDone(adding, 'the add');

              expect((kept.name, kept.unconfirmedSince), ('Second', null));
            },
          );

          test(
            'when Second is added, and Claude refuses its token after 1 s, '
            'then Add says so with its status, and none is kept.',
            () async {
              final adding = subscriptions
                  .add('Second', token)
                  .then<String?>(
                    (_) => null,
                    onError: (Object error) =>
                        (error as AgentException).message,
                  );
              await claude.untilAsked();
              clock.moveTo(added.add(const Duration(seconds: 1)));
              claude.answers(const TokenCheck(refused: 401));
              final refusal = await untilDone(adding, 'the add');

              expect(
                [refusal, await storeHolds()],
                ["Claude didn't accept the token (401)", isEmpty],
              );
            },
          );

          test(
            'when Second is added, and Claude never answers, '
            'then Add says it\'s kept unconfirmed, and so does the store read again.',
            () async {
              final kept = await addUnanswered();

              final since = added.add(Subscriptions.answersWithin);
              expect(
                [(kept.name, kept.unconfirmedSince), await storeHolds()],
                [
                  ('Second', since),
                  [('Second', since)],
                ],
              );
            },
          );

          group(
            'when Second is added, and Claude takes its token after 19 s,',
            () {
              late AgentSubscription kept;

              setUp(() async {
                kept = await addUnanswered();
                clock.moveTo(added.add(const Duration(seconds: 19)));
                claude.answers(const TokenCheck());
                await until(
                  () => subscriptions.all.single.unconfirmedSince == null,
                  what: 'its confirmation',
                );
              });

              test('then Add had said it\'s kept unconfirmed.', () {
                expect(
                  (kept.name, kept.unconfirmedSince),
                  (
                    'Second',
                    added.add(Subscriptions.answersWithin),
                  ),
                );
              });

              test('then the store read again holds it confirmed.', () async {
                expect(await storeHolds(), [('Second', null)]);
              });
            },
          );

          group(
            'when Second is added on Max, and Claude refuses its token with 401 after 25 s,',
            () {
              late AgentSubscription kept;

              setUp(() async {
                final adding = subscriptions.add(
                  'Second',
                  token,
                  plan: SubscriptionPlan.max,
                );
                await claude.untilAsked();
                clock.moveTo(added.add(Subscriptions.answersWithin));
                kept = await untilDone(adding, 'the add');
                clock.moveTo(added.add(const Duration(seconds: 25)));
                claude.answers(const TokenCheck(refused: 401));
                await until(
                  () => subscriptions.all.isEmpty,
                  what: 'Second to go',
                );
              });

              test('then its token is forgotten, in the store too.', () async {
                final row = await AgentSubscription.db.findById(
                  builder.build(),
                  kept.id!,
                );

                expect([row?.token, await storeHolds()], ['', isEmpty]);
              });

              test(
                'then the store read again tells it as refused with 401, on Max.',
                () async {
                  final again = await keptAgain(builder);

                  expect(
                    [
                      for (final row in again.refusedOf(AgentKind.claude))
                        (row.name, row.refusedWith, row.plan),
                    ],
                    [('Second', 401, SubscriptionPlan.max)],
                  );
                },
              );

              test('then no log line holds its token.', () {
                expect(log.where((line) => line.contains(token)), isEmpty);
              });
            },
          );

          test(
            'when Add is pressed twice for Second while Claude is asked, and Claude takes its token, '
            'then both are answered with the one Second kept, Claude asked once.',
            () async {
              final first = subscriptions.add('Second', token);
              final second = subscriptions.add('Second', token);
              await claude.untilAsked();
              claude.answers(const TokenCheck());
              final kept = await untilDone(
                Future.wait([first, second]),
                'both adds',
              );

              expect(
                [
                  for (final each in kept) each.id,
                  ...claude.asked,
                  subscriptions.all.length,
                ],
                [kept.first.id, kept.first.id, token, 1],
              );
            },
          );

          test(
            'when Second is added with another token while Claude is asked about the first, '
            'then it\'s refused at once, as being added already.',
            () async {
              final first = subscriptions.add('Second', token);
              final refusal = await untilDone(
                subscriptions
                    .add('second', 'another-token')
                    .then<String?>(
                      (_) => null,
                      onError: (Object error) =>
                          (error as AgentException).message,
                    ),
                'the second add',
              );
              await claude.untilAsked();
              claude.answers(const TokenCheck());
              await first;

              expect(refusal, 'second is being added already');
            },
          );

          test(
            'when Second is being added, and what Main reads is kept meanwhile, '
            'then that is kept with Claude not answering yet.',
            () async {
              final adding = subscriptions.add('Second', token);
              await claude.untilAsked();
              await untilDone(
                subscriptions.keepWindows(
                  AgentKind.claude,
                  null,
                  UsageReading(added, [
                    weekWindow(used: 40, resetsAt: DateTime.utc(2026, 12, 30)),
                  ]),
                ),
                'Main\'s windows',
              );
              final main = subscriptions.windowsOf(AgentKind.claude, null);
              claude.answers(const TokenCheck());
              await adding;

              expect(main?.windows.single.usedPercent, 40.0);
            },
          );
        },
      );

      group(
        'Given Second kept unconfirmed, as Claude couldn\'t be reached to check its token,',
        () {
          late int second;

          setUp(() async {
            await start();
            second = (await addUnanswered()).id!;
            claude.answers(const TokenCheck.untold());
            await untilDone(subscriptions.askAgain(), 'its first check');
          });

          /// Has Claude asked again, answering with [answer].
          Future<void> asksAgain(TokenCheck answer) async {
            final before = claude.asked.length;
            final asked = subscriptions.askAgain();
            await claude.untilAsked(before + 1);
            claude.answers(answer);
            await untilDone(asked, 'the check asked again');
          }

          test(
            'when Claude is asked again and takes its token, '
            'then the store read again holds it confirmed.',
            () async {
              await asksAgain(const TokenCheck());

              expect(await storeHolds(), [('Second', null)]);
            },
          );

          test(
            'when Claude is asked again and can\'t be reached, three times over, '
            'then it\'s still kept, unconfirmed since it was added.',
            () async {
              for (var time = 0; time < 3; time++) {
                await asksAgain(const TokenCheck.untold());
              }

              expect(await storeHolds(), [
                ('Second', added.add(Subscriptions.answersWithin)),
              ]);
            },
          );

          test(
            'when Claude is asked again and refuses its token with 403, '
            'then it goes, told as refused with 403.',
            () async {
              await asksAgain(const TokenCheck(refused: 403));

              expect(
                [
                  await storeHolds(),
                  [
                    for (final row in subscriptions.refusedOf(AgentKind.claude))
                      (row.id, row.refusedWith),
                  ],
                ],
                [
                  isEmpty,
                  [(second, 403)],
                ],
              );
            },
          );

          test(
            'when its first windows are read, as Claude answers under its token alone, '
            'then the store read again holds it confirmed.',
            () async {
              await subscriptions.keepWindows(
                AgentKind.claude,
                second,
                UsageReading(added.add(const Duration(minutes: 1)), [
                  weekWindow(used: 20, resetsAt: DateTime.utc(2026, 12, 30)),
                ]),
              );

              expect(await storeHolds(), [('Second', null)]);
            },
          );

          test(
            'when you remove it while Claude is asked again, and Claude then refuses its token, '
            'then it\'s gone as you removed it, with none told as refused.',
            () async {
              final asked = subscriptions.askAgain();
              await claude.untilAsked(2);
              await subscriptions.remove(second);
              claude.answers(const TokenCheck(refused: 401));
              await untilDone(asked, 'the check asked again');

              expect(
                [subscriptions.all, subscriptions.refusedOf(AgentKind.claude)],
                [isEmpty, isEmpty],
              );
            },
          );
        },
      );

      group(
        'Given Grok\'s Second, whose sign-out hasn\'t ended since you removed it,',
        () {
          late Subscriptions store;
          late Completer<void> signedOut;
          late Future<void> removing;
          late int second;

          setUp(() async {
            signedOut = Completer<void>();
            final signingOut = Completer<void>();
            store = await keptSubscriptions(
              builder,
              check: (_) async => const TokenCheck(),
              now: () => added,
              signOut: (_, _) {
                signingOut.complete();
                return signedOut.future;
              },
            );
            final folder = (await scratchFolder()).path;
            second = (await store.addLogin(
              AgentKind.grok,
              'Second',
              '$folder/auth.json',
            )).id!;
            removing = store.remove(second);
            await untilDone(signingOut.future, 'its sign-out to start');
          });

          test(
            'when Claude\'s Third is added in another window, '
            'then it\'s kept at once beside no Second, the sign-out still going (S779; S802).',
            () async {
              await untilDone(store.add('Third', token), 'the add');
              final kept = [for (final row in store.all) row.name];
              signedOut.complete();
              await removing;

              expect(kept, ['Third']);
            },
          );

          test(
            'when you remove it again, and its sign-out ends, '
            'then both removals are done, and none is kept.',
            () async {
              final again = store.remove(second);
              signedOut.complete();
              await untilDone(Future.wait([removing, again]), 'the removals');

              expect(store.all, isEmpty);
            },
          );
        },
      );

      test(
        'Given Grok\'s Second kept, and a server that starts, still reading what it keeps, '
        'when you remove Second, and the read ends, '
        'then Grok signs its login out while its file is there, and the file goes.',
        () async {
          final file = File('${(await scratchFolder()).path}/auth.json');
          await file.writeAsString('{"made":"up"}');
          final second = await (await keptSubscriptions(
            builder,
          )).addLogin(AgentKind.grok, 'Second', file.path);
          final reading = Completer<void>();
          final read = Completer<void>();
          final signedOut = <(String, bool)>[];
          final starting = Subscriptions(
            withSession: <T>(Future<T> Function(Session session) action) async {
              if (!reading.isCompleted) reading.complete();
              await untilDone(read.future, 'the read let go on');
              return action(builder.build());
            },
            signOut: (_, path) async =>
                signedOut.add((path, File(path).existsSync())),
          );
          addTearDown(starting.close);
          final started = starting.start();
          await untilDone(reading.future, 'the read to start');

          final removing = starting.remove(second.id!);
          read.complete();
          await untilDone(Future.wait([started, removing]), 'the removal');

          expect(
            [signedOut, file.existsSync()],
            [
              [(file.path, true)],
              false,
            ],
          );
        },
      );

      group(
        'Given Second, which Claude refused the token of after it was added,',
        () {
          late int second;

          setUp(() async {
            await start();
            second = (await addUnanswered()).id!;
            claude.answers(const TokenCheck(refused: 401));
            await until(
              () => subscriptions.refusedOf(AgentKind.claude).isNotEmpty,
              what: 'its refusal',
            );
          });

          test(
            'when you remove it, '
            'then the store read again tells it no more.',
            () async {
              await subscriptions.remove(second);
              final again = await keptAgain(builder);

              expect(again.refusedOf(AgentKind.claude), isEmpty);
            },
          );

          test(
            'when it\'s added again as "second" and Claude takes its new token, '
            'then the store read again holds the new one, and tells the refused one no more.',
            () async {
              final adding = subscriptions.add('second', 'a-new-token');
              await claude.untilAsked(2);
              claude.answers(const TokenCheck());
              await untilDone(adding, 'the add');
              final again = await keptAgain(builder);

              expect(
                [
                  [for (final row in again.all) (row.name, row.token)],
                  again.refusedOf(AgentKind.claude),
                ],
                [
                  [('second', 'a-new-token')],
                  isEmpty,
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
