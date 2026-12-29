import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart'
    show AccountException;
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/subscriptions.dart';

/// Grok's subscriptions kept (S319; subscriptions.md, One machine for every
/// agent): each one by its name and the login file its own login wrote,
/// with no token; each agent's names its own, Claude's beside Grok's; a
/// removed one's file goes with it, signed out first (S411), and goes even
/// when its sign-out fails. Claude's are tokens, never login files.
void main() {
  final added = DateTime.utc(2026, 12, 6, 8);

  withServerpod('Grok\'s subscriptions kept', (builder, _) {
    test(
      'Given Grok\'s Second kept, its login in the data folder of another PC, '
      'when a backup brings it back in this PC\'s data folder, and the server starts, '
      'then Second\'s login is the one in this PC\'s data folder (S802).',
      () async {
        const login = 'logins/grok/fedcba9876543210/auth.json';
        final subscriptions = await keptSubscriptions(builder);
        await subscriptions.addLogin(
          AgentKind.grok,
          'Second',
          '/another/pc/ruddr/$login',
        );

        final here = await keptAgain(
          builder,
          logins: LoginFolders('/this/pc/data/logins'),
        );

        expect(here.all.single.loginFile, '/this/pc/data/$login');
      },
    );

    group(
      'Given Grok\'s Second kept, its login file made up in a scratch folder,',
      () {
        late Subscriptions subscriptions;
        late File login;

        setUp(() async {
          subscriptions = await keptSubscriptions(builder, now: () => added);
          login = File('${(await scratchFolder()).path}/second/auth.json');
          await login.create(recursive: true);
          await login.writeAsString('{"made":"up"}');
          await subscriptions.addLogin(AgentKind.grok, 'Second', login.path);
        });

        test(
          'when the store is read again, '
          'then it holds Grok\'s Second by its login file, with no token.',
          () async {
            final kept = (await keptAgain(builder)).all.single;

            expect(
              (kept.agentKind, kept.name, kept.loginFile, kept.token),
              (AgentKind.grok, 'Second', login.path, ''),
            );
          },
        );

        test(
          'when Claude\'s Second is added, '
          'then it\'s kept beside Grok\'s, each agent\'s names its own.',
          () async {
            await subscriptions.add('Second', 'sk-ant-oat01-second-made-up');

            expect(
              [for (final row in subscriptions.all) (row.agentKind, row.name)],
              [(AgentKind.grok, 'Second'), (AgentKind.claude, 'Second')],
            );
          },
        );

        test(
          'when another of Grok\'s is added as "second", '
          'then it\'s refused as taken, and Second alone is kept.',
          () async {
            final again = subscriptions.addLogin(
              AgentKind.grok,
              'second',
              '${login.parent.path}/another.json',
            );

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
          'then its login file is gone, and its row names it no more.',
          () async {
            final id = subscriptions.all.single.id!;

            await subscriptions.remove(id);

            expect(
              [
                login.existsSync(),
                (await AgentSubscription.db.findById(
                  builder.build(),
                  id,
                ))?.loginFile,
              ],
              [false, isNull],
            );
          },
        );
      },
    );

    group(
      'Given Grok\'s Second kept, its login file made up in a scratch folder, and Grok\'s sign-out noting each login it signs out and whether its file was there,',
      () {
        late Subscriptions subscriptions;
        late File login;
        late List<(AgentKind, String, bool)> signedOut;

        setUp(() async {
          signedOut = [];
          subscriptions = await keptSubscriptions(
            builder,
            now: () => added,
            signOut: (kind, file) async =>
                signedOut.add((kind, file, File(file).existsSync())),
          );
          login = File('${(await scratchFolder()).path}/second/auth.json');
          await login.create(recursive: true);
          await login.writeAsString('{"made":"up"}');
          await subscriptions.addLogin(AgentKind.grok, 'Second', login.path);
        });

        group('when it\'s removed,', () {
          setUp(() async {
            await subscriptions.remove(subscriptions.all.single.id!);
          });

          test(
            'then Grok signed its login out first, while its file was still there (S411).',
            () {
              expect(signedOut, [(AgentKind.grok, login.path, true)]);
            },
          );

          test('then its login file is gone.', () {
            expect(login.existsSync(), isFalse);
          });
        });
      },
    );

    group(
      'Given Grok\'s Second kept, its login file made up in a scratch folder, and Grok\'s sign-out failing, saying "Error: offline",',
      () {
        late Subscriptions subscriptions;
        late File login;
        late List<String> log;

        setUp(() async {
          log = [];
          subscriptions = await keptSubscriptions(
            builder,
            now: () => added,
            log: log,
            signOut: (kind, file) async =>
                throw const AccountException('Error: offline'),
          );
          login = File('${(await scratchFolder()).path}/second/auth.json');
          await login.create(recursive: true);
          await login.writeAsString('{"made":"up"}');
          await subscriptions.addLogin(AgentKind.grok, 'Second', login.path);
        });

        group('when it\'s removed,', () {
          setUp(() async {
            await subscriptions.remove(subscriptions.all.single.id!);
          });

          test(
            'then its login file is gone all the same, and none is kept (S411).',
            () {
              expect(
                [login.existsSync(), subscriptions.all],
                [false, isEmpty],
              );
            },
          );

          test('then the log says why it wasn\'t signed out.', () {
            expect(
              log,
              contains('Second couldn\'t be signed out: Error: offline'),
            );
          });
        });
      },
    );

    group('Given none kept besides Main,', () {
      late Subscriptions subscriptions;

      setUp(() async {
        subscriptions = await keptSubscriptions(builder, now: () => added);
      });

      test(
        'when Claude\'s Second is added by a login file, '
        'then it\'s refused, as Claude\'s are tokens, and none is kept.',
        () async {
          final added = subscriptions.addLogin(
            AgentKind.claude,
            'Second',
            '/srv/ruddr/logins/second/auth.json',
          );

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
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
