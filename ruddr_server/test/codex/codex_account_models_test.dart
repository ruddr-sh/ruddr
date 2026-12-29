import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/agent_versions.dart';
import 'package:ruddr_server/src/agents/model_part.dart' show ReadModel;
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../chats/support/installed_programs.dart';
import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// Each account of Codex's lists its own models (S534; goals.md, *The box's ◎
/// sets one*): Codex sets a goal only where none of an account's models has a
/// persistent mode, so its Second may set one where its Main doesn't.
void main() {
  /// A model with no persistent mode, and one with it.
  const luna = (
    id: 'gpt-6-luna',
    name: 'GPT-6-Luna',
    efforts: ['low', 'high'],
  );
  const astra = (
    id: 'gpt-6.3-astra',
    name: 'GPT-6.3-Astra',
    efforts: ['low', 'high', 'persistent'],
  );

  withServerpod(
    'Codex\'s models on each account',
    (builder, _) {
      group(
        'Given Codex\'s Main, whose models hold one with a persistent mode, and Second, whose models hold none, each listed as Codex\'s version was found,',
        () {
          late String kept;
          late Subscriptions subscriptions;
          late ModelReads reads;
          late List<AgentKind> told;

          /// What each login lists, by its file; one with none fails.
          final onLogins = <String, List<ReadModel>>{};

          /// The server's reads of Codex's models, on [onLogins], its Main
          /// listing what it kept (mechanics only).
          ModelReads readsNow() {
            final reads = ModelReads(keptAt: kept);
            addTearDown(reads.close);
            addTearDown(
              reads.followAccounts(
                subscriptions,
                read: (kind, login) async =>
                    onLogins[login] ??
                    (throw const AccountException('unreachable')),
              ),
            );
            return reads;
          }

          /// Has [reads] ask Codex's accounts, as its version is found
          /// (mechanics only).
          Future<void> versionFound(ModelReads reads) async {
            final versions = AgentVersions(
              run: InstalledPrograms(
                claude: null,
                codex: 'codex-cli 0.180.0',
              ).run,
            );
            addTearDown(versions.close);
            reads.follow(versions);
            await versions.read();
          }

          setUp(() async {
            kept = '${(await scratchFolder()).path}/models.json';
            await File(kept).writeAsString(
              keptModelsText({
                AgentKind.codex: [luna, astra],
              }),
            );
            subscriptions = await keptSubscriptions(builder);
            onLogins
              ..clear()
              ..['/logins/second/auth.json'] = [luna];
            await subscriptions.addLogin(
              AgentKind.codex,
              'Second',
              '/logins/second/auth.json',
            );
            reads = readsNow();
            told = [];
            final listening = reads.changes.listen(told.add);
            addTearDown(listening.cancel);
            await versionFound(reads);
            await until(() => told.isNotEmpty, what: 'Second\'s models read');
          });

          /// Codex as the server describes it to the apps (mechanics only).
          AgentDescriptor codexIn(ModelReads reads) => descriptorsOf(
            reads,
          ).singleWhere((agent) => agent.kind == AgentKind.codex);

          test(
            'when it is described to the apps, '
            'then Second alone sets a goal, and its Main none.',
            () {
              final described = codexIn(reads);

              expect(
                [
                  described.goalsOn,
                  described.can.contains(AgentCan.goals),
                ],
                [
                  ['Second'],
                  false,
                ],
              );
            },
          );

          test(
            'when Third is signed in, its models holding none with that mode, '
            'then the apps are told Codex\'s models changed, and it sets a goal too.',
            () async {
              told.clear();
              onLogins['/logins/third/auth.json'] = [luna];
              await subscriptions.addLogin(
                AgentKind.codex,
                'Third',
                '/logins/third/auth.json',
              );
              await until(() => told.isNotEmpty, what: 'Third\'s models read');

              expect(codexIn(reads).goalsOn, ['Second', 'Third']);
            },
          );

          test(
            'when Codex\'s version moves, one of Second\'s models having a persistent mode by then, '
            'then no account of it sets a goal.',
            () async {
              told.clear();
              onLogins['/logins/second/auth.json'] = [luna, astra];
              await versionFound(reads);
              await until(() => told.isNotEmpty, what: 'Second read again');

              expect(codexIn(reads).goalsOn, isEmpty);
            },
          );

          test(
            'when the server starts again and Second is out of reach, '
            'then Second sets a goal still, by the list it gave last.',
            () async {
              await reads.close();
              onLogins.clear();
              final again = readsNow();
              await versionFound(again);

              expect(codexIn(again).goalsOn, ['Second']);
            },
          );

          test(
            'when Second is removed, '
            'then no account of it sets a goal.',
            () async {
              await subscriptions.remove(
                subscriptions.of(AgentKind.codex).single.id!,
              );

              expect(codexIn(reads).goalsOn, isEmpty);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );

  group(
    'Given Codex\'s recorded models list, and a login\'s home beside Main\'s,',
    () {
      late String main;
      late String home;
      late File homes;
      late ProviderAccounts accounts;

      setUp(() async {
        final folder = (await scratchFolder()).path;
        main = '$folder/main';
        home = '$folder/logins/codex/0123456789abcdef';
        homes = File('$folder/homes');
        await Directory(main).create();
        await Directory(home).create(recursive: true);
        accounts = ProviderAccounts(
          models: {
            AgentKind.codex: [
              '/bin/sh',
              '-c',
              r'printf "%s\n%s\n" "$CODEX_HOME" "$CODEX_SQLITE_HOME" > "$0"; '
                  r'exec "$@"',
              homes.path,
              ...Player(Kit.named('codex')).programTaking('models.jsonl'),
              ...programOf(AgentKind.codex)!.models!.flags,
            ],
          },
          homes: {AgentKind.codex: main},
        );
        addTearDown(accounts.close);
      });

      group('when the login\'s models are listed,', () {
        late List<ReadModel> listed;

        setUp(() async {
          listed = await accounts.modelsOn(
            AgentKind.codex,
            '$home/auth.json',
          );
        });

        test('then they are those it lists, the first gpt-6.3-astra.', () {
          expect(listed.first.id, 'gpt-6.3-astra');
        });

        test(
          'then its app server ran in the login\'s home, its databases Main\'s.',
          () {
            expect(homes.readAsLinesSync(), [home, main]);
          },
        );
      });
    },
  );
}
