import 'dart:io';

import 'package:ruddr_server/src/agents/feature_reads.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/subscriptions.dart';
import '../support/scratch_files.dart';
import '../team/support/team_support.dart' show runOf;
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/codex_homes.dart';
import 'support/stand_in_codex.dart';

/// Chats on Codex's subscriptions (S572; subscriptions.md, *Codex's
/// subscriptions*): a chat on one launches in its own home, `CODEX_HOME`,
/// its databases Main's, `CODEX_SQLITE_HOME`, each set again after your
/// profile, and its home linking Main's, so its session is Main's, in
/// `~/.codex`; a resume takes the chat's, its session as it ran, and its
/// hooks have Main's state. Every Codex launch keeps
/// `cli_resume_account_check` off once Codex has had a login besides Main;
/// until then Main's launches as before, to the byte (the coordinator's
/// answer 1). An installed Codex that doesn't know that name, and refuses
/// to start on it, is launched without it, and nothing is said (L661).
void main() {
  const session = 'c0ffee00-0000-4000-8000-000000000572';
  const resumeCheckOff = ['-c', 'features.cli_resume_account_check=false'];

  /// What [run], a `terminal.run`, names in Codex's two variables.
  (Object?, Object?) homesIn(Map<String, Object?> run) => (
    (run['env']! as Map)['CODEX_HOME'],
    (run['env']! as Map)['CODEX_SQLITE_HOME'],
  );

  /// [run]'s argv.
  List<String> argvOf(Map<String, Object?> run) =>
      (run['argv']! as List).cast<String>();

  /// Whether [argv] holds [flags], in their order, next to each other.
  bool holds(List<String> argv, List<String> flags) => [
    for (var i = 0; i + flags.length <= argv.length; i++)
      [for (var j = 0; j < flags.length; j++) argv[i + j] == flags[j]].every(
        (same) => same,
      ),
  ].any((found) => found);

  withServerpod(
    'Chats on Codex\'s subscriptions',
    (builder, _) {
      /// Codex's Main home in a scratch folder, holding sessions and the
      /// config.toml [config] writes for its path, and its login folders
      /// beside it (mechanics only).
      Future<({String main, LoginFolders folders})> homes({
        String Function(String main)? config,
      }) async {
        final folder = (await scratchFolder()).path;
        final main = '$folder/main';
        await Directory('$main/sessions').create(recursive: true);
        await File(
          '$main/config.toml',
        ).writeAsString(config?.call(main) ?? 'model = "gpt-6-luna"\n');
        return (main: main, folders: LoginFolders('$folder/logins'));
      }

      group(
        'Given Codex\'s Second kept, its own home among Codex\'s login folders, Codex\'s Main home holding sessions and config.toml, and new chats starting on Second,',
        () {
          late PauseWorld world;
          late int second;
          late String main;
          late String home;

          setUp(() async {
            final made = await homes();
            main = made.main;
            home = await made.folders.make(AgentKind.codex);
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.addLogin(
              AgentKind.codex,
              'Second',
              '$home/auth.json',
            )).id!;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => second,
              homes: {AgentKind.codex: main},
            );
          });

          group('when a Codex chat launches,', () {
            late AgentView launched;
            late Map<String, Object?> run;

            setUp(() async {
              launched = await world.launch(kind: AgentKind.codex);
              run = runOf(world.core, launched.chatId);
            });

            test('then its chat runs on Second.', () {
              expect(world.chatOf(launched.chatId).subscriptionId, second);
            });

            test(
              'then hc runs Codex in Second\'s home, its databases Main\'s, both set again after your profile.',
              () {
                expect(
                  [
                    argvOf(run).take(3),
                    (run['env']! as Map)['CODEX_HOME'],
                    (run['env']! as Map)['CODEX_SQLITE_HOME'],
                    (run['env']! as Map)['${LoginShell.keptPrefix}CODEX_HOME'],
                    (run['env']!
                        as Map)['${LoginShell.keptPrefix}CODEX_SQLITE_HOME'],
                  ],
                  [
                    LoginShell.bash.keeping([
                      'CODEX_HOME',
                      'CODEX_SQLITE_HOME',
                    ]),
                    home,
                    main,
                    home,
                    main,
                  ],
                );
              },
            );

            test('then its terminal is labelled with Second.', () {
              expect(
                (run['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                '$second',
              );
            });

            test(
              'then Second\'s home links Main\'s sessions, config.toml and rules, so its session is Main\'s, and Ruddr\'s own rule there is its too.',
              () {
                expect(linksIn(home), {
                  'config.toml': '$main/config.toml',
                  'rules': '$main/rules',
                  'sessions': '$main/sessions',
                });
              },
            );

            test('then it keeps cli_resume_account_check off.', () {
              expect(holds(argvOf(run), resumeCheckOff), isTrue);
            });
          });
        },
      );

      group(
        'Given Codex\'s Second kept, its own home among Codex\'s login folders, a Codex chat launched on it, reporting session c0ffee00-0000-4000-8000-000000000572, its turn ended, paused, and new chats starting on Main since,',
        () {
          late PauseWorld world;
          late int second;
          late String main;
          late String home;
          late AgentView paused;

          setUp(() async {
            final made = await homes();
            main = made.main;
            home = await made.folders.make(AgentKind.codex);
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.addLogin(
              AgentKind.codex,
              'Second',
              '$home/auth.json',
            )).id!;
            int? startsOn = second;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => startsOn,
              homes: {AgentKind.codex: main},
            );
            paused = await codexIn(world, session: session, state: 'idle');
            await world.pauses.pause(paused.chatId);
            await until(
              () => world.stateOf(paused.chatId).pausedAt != null,
              what: 'its pause',
            );
            startsOn = null;
          });

          group('when you resume it,', () {
            late Map<String, Object?> run;

            setUp(() async {
              await world.agents.resume(paused.chatId);
              run = runOf(world.core, paused.chatId);
            });

            test(
              'then it comes back in Second\'s home, its databases Main\'s, its terminal labelled with Second.',
              () {
                expect(
                  [
                    homesIn(run),
                    (run['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                  ],
                  [(home, main), '$second'],
                );
              },
            );

            test(
              'then it resumes session c0ffee00-0000-4000-8000-000000000572 as it ran.',
              () {
                expect(argvOf(run).sublist(argvOf(run).length - 2), [
                  'resume',
                  session,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given no login of Codex\'s besides Main ever kept, and Codex\'s Main home holding sessions and config.toml,',
        () {
          late PauseWorld world;

          setUp(() async {
            final made = await homes();
            world = await PauseWorld.start(
              builder,
              subscriptions: await keptSubscriptions(builder),
              credentials: '${(await scratchFolder()).path}/credentials',
              homes: {AgentKind.codex: made.main},
            );
          });

          test(
            'when a Codex chat launches, '
            'then it runs on Main as before: no home, no databases\' variable, no copy kept, a shell of no login, and no flag of one.',
            () async {
              final launched = await world.launch(kind: AgentKind.codex);
              final run = runOf(world.core, launched.chatId);
              final env = (run['env']! as Map).cast<String, String>();

              expect(
                [
                  world.chatOf(launched.chatId).subscriptionId,
                  [
                    for (final name in env.keys)
                      if (name.startsWith('CODEX_') ||
                          name.startsWith(LoginShell.keptPrefix))
                        name,
                  ],
                  argvOf(run).take(3),
                  argvOf(run).any(
                    (word) =>
                        word.contains('cli_resume_account_check') ||
                        word.startsWith('hooks.state='),
                  ),
                ],
                [isNull, isEmpty, LoginShell.bash.exec, false],
              );
            },
          );
        },
      );

      group(
        'Given Codex\'s Second removed since it was kept, and Codex\'s Main home holding sessions and config.toml,',
        () {
          late PauseWorld world;

          setUp(() async {
            final made = await homes();
            final home = await made.folders.make(AgentKind.codex);
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.addLogin(
              AgentKind.codex,
              'Second',
              '$home/auth.json',
            )).id!;
            await subscriptions.remove(second);
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              homes: {AgentKind.codex: made.main},
            );
          });

          test(
            'when a Codex chat launches on Main, '
            'then it keeps cli_resume_account_check off, as a session made on Second may resume on Main, and runs in no home of a login.',
            () async {
              final launched = await world.launch(kind: AgentKind.codex);
              final run = runOf(world.core, launched.chatId);

              expect(
                [holds(argvOf(run), resumeCheckOff), homesIn(run)],
                [true, (null, null)],
              );
            },
          );
        },
      );

      group(
        'Given Codex\'s Second kept, its own home among Codex\'s login folders, Codex\'s Main config.toml trusting Ruddr\'s SessionStart hook in its hooks.json and keeping another hook there off, and new chats starting on Second,',
        () {
          late PauseWorld world;
          late String home;

          setUp(() async {
            final made = await homes(
              config: (main) => [
                '[hooks.state."$main/hooks.json:session_start:0:0"]',
                'trusted_hash = "sha256:ruddr-session-start-made-up"',
                '',
                '[hooks.state."$main/hooks.json:stop:1:0"]',
                'trusted_hash = "sha256:a-stop-hook-made-up"',
                'enabled = false',
                '',
              ].join('\n'),
            );
            home = await made.folders.make(AgentKind.codex);
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.addLogin(
              AgentKind.codex,
              'Second',
              '$home/auth.json',
            )).id!;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => second,
              homes: {AgentKind.codex: made.main},
            );
          });

          test(
            'when a Codex chat launches, '
            'then its launch gives Second\'s SessionStart hook Main\'s trust, and the hook off in Main stays off there.',
            () async {
              final launched = await world.launch(kind: AgentKind.codex);
              final here = Directory(home).resolveSymbolicLinksSync();

              expect(statesOf(argvOf(runOf(world.core, launched.chatId))), {
                '$here/hooks.json:session_start:0:0': {
                  'trusted_hash': 'sha256:ruddr-session-start-made-up',
                },
                '$here/hooks.json:stop:1:0': {
                  'trusted_hash': 'sha256:a-stop-hook-made-up',
                  'enabled': false,
                },
              });
            },
          );
        },
      );

      /// A server with Codex's Second kept, new chats starting on it, that
      /// asks [codex] for its features.
      Future<PauseWorld> onSecond(StandInCodex codex) async {
        final made = await homes();
        final home = await made.folders.make(AgentKind.codex);
        final subscriptions = await keptSubscriptions(builder);
        final second = (await subscriptions.addLogin(
          AgentKind.codex,
          'Second',
          '$home/auth.json',
        )).id!;
        final world = await PauseWorld.start(
          builder,
          subscriptions: subscriptions,
          credentials: '${(await scratchFolder()).path}/credentials',
          startsOn: () async => second,
          homes: {AgentKind.codex: made.main},
        );
        world.agents.features = FeatureReads(
          programs: {AgentKind.codex: codex.path},
          shell: const ['/usr/bin/env'],
        );
        return world;
      }

      /// The features chat [chatId]'s last launch turned off.
      List<String> turnedOff(PauseWorld world, int chatId) => [
        for (final word in argvOf(runOf(world.core, chatId)))
          if (word.startsWith('features.')) word,
      ];

      /// What chat [chatId]'s thread says of features, as a device that
      /// opens it reads it.
      Future<List<String?>> saidOf(PauseWorld world, int chatId) async => [
        for (final item in (await world.transcripts.page(chatId)).items)
          if (item.text?.contains('feature') ?? false) item.text,
      ];

      group(
        'Given Codex\'s Second kept, new chats starting on it, and a Codex that no longer knows cli_resume_account_check,',
        () {
          late PauseWorld world;

          setUp(() async {
            world = await onSecond(
              StandInCodex(await newScratch('codex'))..having(['plugins']),
            );
          });

          test(
            'when a Codex chat launches, '
            'then it starts without that name, and its thread says nothing of it.',
            () async {
              final launched = await codexIn(
                world,
                session: session,
                state: 'idle',
              );
              final said = await saidOf(world, launched.chatId);

              expect(
                [turnedOff(world, launched.chatId), said],
                [isEmpty, isEmpty],
              );
            },
          );
        },
      );

      group(
        'Given Codex\'s Second kept, and a Codex chat launched on it, reporting session c0ffee00-0000-4000-8000-000000000572, by a Codex that knows cli_resume_account_check, and paused,',
        () {
          late StandInCodex codex;
          late PauseWorld world;
          late AgentView paused;
          late List<String> launchedWith;

          setUp(() async {
            codex = StandInCodex(await newScratch('codex'))
              ..having(['cli_resume_account_check']);
            world = await onSecond(codex);
            paused = await codexIn(world, session: session, state: 'idle');
            launchedWith = turnedOff(world, paused.chatId);
            await world.pauses.pause(paused.chatId);
            await until(
              () => world.stateOf(paused.chatId).pausedAt != null,
              what: 'its pause',
            );
          });

          test(
            'when you resume it, '
            'then its session comes back with cli_resume_account_check off, as it launched.',
            () async {
              await world.agents.resume(paused.chatId);

              expect(
                [
                  launchedWith,
                  turnedOff(world, paused.chatId),
                  argvOf(runOf(world.core, paused.chatId)).last,
                ],
                [
                  ['features.cli_resume_account_check=false'],
                  ['features.cli_resume_account_check=false'],
                  session,
                ],
              );
            },
          );

          test(
            'when Codex is updated to one that no longer knows that name, and you resume it, '
            'then its session comes back without it, and its thread says nothing of it.',
            () async {
              codex.having(['plugins']);
              await world.agents.resume(paused.chatId);
              await world.readyResumed(paused);
              final said = await saidOf(world, paused.chatId);

              expect(
                [
                  launchedWith,
                  turnedOff(world, paused.chatId),
                  argvOf(runOf(world.core, paused.chatId)).last,
                  said,
                ],
                [
                  ['features.cli_resume_account_check=false'],
                  isEmpty,
                  session,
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
