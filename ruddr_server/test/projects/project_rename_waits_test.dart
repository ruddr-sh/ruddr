import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show sends, teamRoles, tokenOf;
import 'support/rename_world.dart';

/// What changes while a project's rename waits (S129; agents.md, Rename):
/// for the server's work in any of its folders, its worktrees beside it
/// included; for its agents to pause, one started meanwhile among them;
/// for another project's rename to end its moves, one at a time. What it
/// finds once it goes on is what it moves, and a name taken meanwhile is
/// refused then, nothing moved.
void main() {
  withServerpod(
    'A project\'s rename, as it waits',
    (builder, _) {
      /// What [rename] was refused with; null when it wasn't.
      Future<AgentException?> refusalOf(
        Future<Object?> Function() rename,
      ) async {
        try {
          await rename();
          return null;
        } on AgentException catch (error) {
          return error;
        }
      }

      group(
        'Given project herdlet with a Claude chat in it, idle, reporting session "s129-taken", '
        'a folder other beside it, and the server\'s work running in herdlet,',
        () {
          late RenameWorld world;
          late AgentView claude;
          late Completer<void> land;
          late String other;

          setUpAll(() async {
            world = await RenameWorld.start(builder, name: 'herdlet');
            claude = await world.claude(
              session: 's129-taken',
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            other = '${world.parent}/other';
            await Directory(other).create();
            land = Completer<void>();
            addTearDown(() {
              if (!land.isCompleted) land.complete();
            });
            unawaited(
              world.work.run(
                world.folder,
                ReviewWorktrees.landOf(const ['S1']),
                () => land.future,
              ),
            );
          });

          group(
            'when you rename it to ruddlet, a link ruddlet to other made while it waits, and then the work ends,',
            () {
              late AgentException? error;
              late List<Object?> after;
              late List<Object?> agent;

              setUpAll(() async {
                final renaming = refusalOf(
                  () => world.renames.rename(world.projectId, 'ruddlet'),
                );
                await until(
                  () => world.events.last.project?.renaming?.waiting ?? false,
                );
                await Link('${world.parent}/ruddlet').create(other);
                land.complete();
                error = await renaming;
                after = [
                  FileSystemEntity.typeSync(world.folder, followLinks: false),
                  await Link('${world.parent}/ruddlet').target(),
                  (await world.projects.project(world.projectId)).folder,
                ];
                await until(() => world.chats.agentOf(claude.chatId) != null);
                agent = [
                  world.chats.stateOf(claude.chatId).pausedAt,
                  world.foldersRunFor(claude.chatId).last,
                  RenameWorld.valueAfter(
                    world.chats.runsOf(claude.chatId).last,
                    '--resume',
                  ),
                ];
              });

              test(
                'then it\'s refused as invalid, ruddlet named as there already.',
                () {
                  expect(
                    (error?.kind, error?.message),
                    (
                      AgentErrorKind.invalid,
                      'nothing moved: ${world.parent}/ruddlet is there already',
                    ),
                  );
                },
              );

              test(
                'then herdlet stays the project\'s folder, and the link ruddlet still points at other.',
                () {
                  expect(after, [
                    FileSystemEntityType.directory,
                    other,
                    world.folder,
                  ]);
                },
              );

              test(
                'then its Claude agent isn\'t left paused: it runs in herdlet on session "s129-taken".',
                () {
                  expect(agent, [null, world.folder, 's129-taken']);
                },
              );
            },
          );
        },
      );

      group(
        'Given project herdlet with a folder notes in it, and the server\'s work running in herdlet,',
        () {
          late RenameWorld world;
          late Completer<void> land;

          setUpAll(() async {
            world = await RenameWorld.start(builder, name: 'herdlet');
            await Directory('${world.folder}/notes').create();
            land = Completer<void>();
            addTearDown(() {
              if (!land.isCompleted) land.complete();
            });
            unawaited(
              world.work.run(
                world.folder,
                ReviewWorktrees.landOf(const ['S1']),
                () => land.future,
              ),
            );
          });

          group(
            'when you rename it to ruddlet, a Claude chat started in herdlet/notes while it waits, reporting session "s129-late", '
            'and then the work ends,',
            () {
              late String renamed;
              late List<String?> back;
              late bool transcript;

              setUpAll(() async {
                renamed = '${world.parent}/ruddlet';
                final renaming = world.renames.rename(
                  world.projectId,
                  'ruddlet',
                );
                await until(
                  () => world.events.last.project?.renaming?.waiting ?? false,
                );
                final claude = await world.claude(
                  session: 's129-late',
                  model: 'claude-haiku-5-5',
                  effort: 'low',
                  cwd: '${world.folder}/notes',
                );
                land.complete();
                await renaming;
                back = [
                  world.foldersRunFor(claude.chatId).last,
                  RenameWorld.valueAfter(
                    world.chats.runsOf(claude.chatId).last,
                    '--resume',
                  ),
                ];
                transcript = await File(
                  '${world.claudeFolderOf('$renamed/notes')}/s129-late.jsonl',
                ).exists();
              });

              test(
                'then its Claude agent comes back in ruddlet/notes on session "s129-late".',
                () {
                  expect(back, ['$renamed/notes', 's129-late']);
                },
              );

              test(
                'then its transcript is in Claude\'s folder for ruddlet/notes.',
                () {
                  expect(transcript, isTrue);
                },
              );
            },
          );
        },
      );

      group(
        'Given project herdlet with a working Claude chat in it, reporting session "s129-busy",',
        () {
          late RenameWorld world;
          late AgentView busy;

          setUpAll(() async {
            world = await RenameWorld.start(builder, name: 'herdlet');
            busy = await world.claude(
              session: 's129-busy',
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            await world.chats.status(busy.id, 'working');
          });

          group(
            'when you rename it to ruddlet, a Claude chat started in herdlet while its pause waits for that turn, reporting session "s129-later", '
            'and then the turn ends,',
            () {
              late String renamed;
              late List<String?> back;

              setUpAll(() async {
                renamed = '${world.parent}/ruddlet';
                final renaming = world.renames.rename(
                  world.projectId,
                  'ruddlet',
                );
                await until(
                  () => world.chats.list.rowOf(busy.chatId)?.pausing ?? false,
                );
                final later = await world.claude(
                  session: 's129-later',
                  model: 'claude-haiku-5-5',
                  effort: 'low',
                );
                // Its pause can remove the terminal as soon as this arrives.
                world.chats.terminals.status(busy.id, 'done');
                await renaming;
                back = [
                  world.foldersRunFor(later.chatId).last,
                  RenameWorld.valueAfter(
                    world.chats.runsOf(later.chatId).last,
                    '--resume',
                  ),
                  world.foldersRunFor(busy.chatId).last,
                ];
              });

              test(
                'then the chat started meanwhile pauses too, and comes back in ruddlet on session "s129-later", beside the first.',
                () {
                  expect(back, [renamed, 's129-later', renamed]);
                },
              );
            },
          );
        },
      );

      group(
        'Given project herdlet with a Claude chat in it, idle, reporting session "s129-beside", '
        'a linked worktree beside it, herdlet-light, and the server\'s work running there, as a land\'s from a coordinator there,',
        () {
          late RenameWorld world;
          late AgentView claude;
          late Completer<void> land;

          setUpAll(() async {
            world = await RenameWorld.start(builder, name: 'herdlet');
            claude = await world.claude(
              session: 's129-beside',
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            final light = '${world.parent}/herdlet-light';
            await RenameWorld.git(world.folder, [
              'worktree',
              'add',
              '-q',
              '--detach',
              light,
            ]);
            land = Completer<void>();
            addTearDown(() {
              if (!land.isCompleted) land.complete();
            });
            unawaited(
              world.work.run(
                light,
                ReviewWorktrees.landOf(const ['S1']),
                () => land.future,
              ),
            );
          });

          group(
            'when you rename it to ruddlet, and that work ends once the rename waits for it,',
            () {
              late String renamed;
              late ProjectRenaming? waiting;
              late List<Object?> meanwhile;
              late ProjectView answer;
              late String? ranIn;

              setUpAll(() async {
                renamed = '${world.parent}/ruddlet';
                final renaming = world.renames.rename(
                  world.projectId,
                  'ruddlet',
                );
                await until(
                  () => world.events.last.project?.renaming?.waiting ?? false,
                );
                waiting = world.events.last.project?.renaming;
                meanwhile = [
                  FileSystemEntity.typeSync(world.folder, followLinks: false),
                  (world.chats.agentOf(claude.chatId)?.live ?? false) &&
                      world.chats.stateOf(claude.chatId).pausedAt == null,
                ];
                land.complete();
                answer = await renaming;
                ranIn = world.foldersRunFor(claude.chatId).last;
              });

              test(
                'then while the work runs, its view says it waits to rename to ruddlet.',
                () {
                  expect((waiting?.name, waiting?.waiting), ('ruddlet', true));
                },
              );

              test(
                'then while the work runs, nothing moves and its agent runs on.',
                () {
                  expect(meanwhile, [FileSystemEntityType.directory, true]);
                },
              );

              test(
                'then once the work ends, it renames: ruddlet is its folder, its agent back there.',
                () {
                  expect((answer.folder, ranIn), (renamed, renamed));
                },
              );
            },
          );
        },
      );

      group(
        'Given project herdlet with a Claude chat in it, idle, reporting session "s129-first", hc holding its run in ruddlet, '
        'and project garden beside it, Claude trusting both folders in its config,',
        () {
          late RenameWorld world;
          late int garden;
          late Completer<void> run;
          late Completer<void> asked;

          setUpAll(() async {
            world = await RenameWorld.start(builder, name: 'herdlet');
            await world.claude(
              session: 's129-first',
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            await Directory('${world.parent}/garden').create();
            garden = (await world.projects.make(
              '${world.parent}/garden',
              name: 'garden',
            )).id;
            await File(world.claudeConfig).writeAsString(
              jsonEncode({
                'projects': {
                  world.folder: {'hasTrustDialogAccepted': true},
                  '${world.parent}/garden': {'hasTrustDialogAccepted': true},
                },
              }),
            );
            run = Completer<void>();
            asked = Completer<void>();
            addTearDown(() {
              if (!run.isCompleted) run.complete();
            });
            final answer = world.chats.core.onCall;
            world.chats.core.onCall = (method, params) {
              if (method == 'terminal.run' &&
                  params['cwd'] == '${world.parent}/ruddlet') {
                if (!asked.isCompleted) asked.complete();
                return run.future.then((_) => answer(method, params));
              }
              return answer(method, params);
            };
            addTearDown(() => world.chats.core.onCall = answer);
          });

          group(
            'when you rename herdlet to ruddlet, then garden to meadow as ruddlet\'s agent resumes, and then hc runs it,',
            () {
              late List<Object?> gardenMeanwhile;
              late List<String> folders;
              late Set<String> trusted;

              setUpAll(() async {
                final first = world.renames.rename(world.projectId, 'ruddlet');
                await untilDone(
                  asked.future,
                  'hc asked to run its agent in ruddlet',
                );
                final second = world.renames.rename(garden, 'meadow');
                await until(
                  () => world.events.any(
                    (event) =>
                        event.project?.id == garden &&
                        (event.project?.renaming?.waiting ?? false),
                  ),
                );
                final renaming = world.events
                    .lastWhere((event) => event.project?.id == garden)
                    .project
                    ?.renaming;
                gardenMeanwhile = [
                  renaming?.name,
                  renaming?.waiting,
                  FileSystemEntity.typeSync(
                    '${world.parent}/garden',
                    followLinks: false,
                  ),
                ];
                run.complete();
                folders = [
                  (await first).folder,
                  (await second).folder,
                ];
                final config =
                    jsonDecode(await File(world.claudeConfig).readAsString())
                        as Map<String, Object?>;
                trusted = (config['projects']! as Map<String, Object?>).keys
                    .toSet();
              });

              test(
                'then while herdlet\'s rename moves, garden\'s view says it waits to rename to meadow, and garden hasn\'t moved.',
                () {
                  expect(gardenMeanwhile, [
                    'meadow',
                    true,
                    FileSystemEntityType.directory,
                  ]);
                },
              );

              test('then both are renamed, to ruddlet and to meadow.', () {
                expect(folders, [
                  '${world.parent}/ruddlet',
                  '${world.parent}/meadow',
                ]);
              });

              test(
                'then Claude\'s config trusts ruddlet and meadow, herdlet and garden kept.',
                () {
                  expect(trusted, {
                    world.folder,
                    '${world.parent}/garden',
                    '${world.parent}/ruddlet',
                    '${world.parent}/meadow',
                  });
                },
              );
            },
          );
        },
      );
      group(
        'Given project herdlet with a Claude chat in it, idle, reporting session "s129-ahead", hc holding its run in ruddlet, '
        'and project garden beside it,',
        () {
          late RenameWorld world;
          late int garden;
          late Completer<void> run;
          late Completer<void> asked;

          setUpAll(() async {
            world = await RenameWorld.start(builder, name: 'herdlet');
            await world.claude(
              session: 's129-ahead',
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            await Directory('${world.parent}/garden').create();
            garden = (await world.projects.make(
              '${world.parent}/garden',
              name: 'garden',
            )).id;
            run = Completer<void>();
            asked = Completer<void>();
            addTearDown(() {
              if (!run.isCompleted) run.complete();
            });
            final answer = world.chats.core.onCall;
            world.chats.core.onCall = (method, params) {
              if (method == 'terminal.run' &&
                  params['cwd'] == '${world.parent}/ruddlet') {
                if (!asked.isCompleted) asked.complete();
                return run.future.then((_) => answer(method, params));
              }
              return answer(method, params);
            };
            addTearDown(() => world.chats.core.onCall = answer);
          });

          group(
            'when you rename herdlet to ruddlet, then garden to meadow, a Claude chat started in garden while its rename waits, '
            'reporting session "s129-behind", and then hc runs ruddlet\'s agent,',
            () {
              late String meadow;
              late List<String?> back;
              late bool transcript;

              setUpAll(() async {
                meadow = '${world.parent}/meadow';
                final first = world.renames.rename(world.projectId, 'ruddlet');
                await untilDone(
                  asked.future,
                  'hc asked to run its agent in ruddlet',
                );
                final second = world.renames.rename(garden, 'meadow');
                await until(
                  () => world.events.any(
                    (event) =>
                        event.project?.id == garden &&
                        (event.project?.renaming?.waiting ?? false),
                  ),
                );
                final behind = await world.claude(
                  session: 's129-behind',
                  model: 'claude-haiku-5-5',
                  effort: 'low',
                  cwd: '${world.parent}/garden',
                );
                run.complete();
                await Future.wait([first, second]);
                back = [
                  world.foldersRunFor(behind.chatId).last,
                  RenameWorld.valueAfter(
                    world.chats.runsOf(behind.chatId).last,
                    '--resume',
                  ),
                ];
                transcript = await File(
                  '${world.claudeFolderOf(meadow)}/s129-behind.jsonl',
                ).exists();
              });

              test(
                'then the chat started in garden comes back in meadow on session "s129-behind".',
                () {
                  expect(back, [meadow, 's129-behind']);
                },
              );

              test(
                'then its transcript is in Claude\'s folder for meadow.',
                () {
                  expect(transcript, isTrue);
                },
              );
            },
          );
        },
      );

      group(
        'Given project herdlet with a coordinator on Claude in it, idle, reporting session "s129-lead", '
        'and its member in the implementer role starting, hc holding its run,',
        () {
          late RenameWorld world;
          late AgentView coordinator;
          late Completer<void> run;
          late Future<String> starting;

          setUpAll(() async {
            world = await RenameWorld.start(
              builder,
              name: 'herdlet',
              roles: await teamRoles(),
            );
            coordinator = await world.claude(
              session: 's129-lead',
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            run = Completer<void>();
            final asked = Completer<void>();
            addTearDown(() {
              if (!run.isCompleted) run.complete();
            });
            final answer = world.chats.core.onCall;
            world.chats.core.onCall = (method, params) {
              if (method == 'terminal.run' &&
                  params['parent'] != null &&
                  !asked.isCompleted) {
                asked.complete();
                return run.future.then((_) => answer(method, params));
              }
              return answer(method, params);
            };
            addTearDown(() => world.chats.core.onCall = answer);
            starting = world.chats.team.start(
              tokenOf(world.chats.core, coordinator.chatId),
              role: 'implementer',
              task: 'Fix the parser',
            );
            await untilDone(asked.future, 'hc asked to run the member');
          });

          group(
            'when you rename it to ruddlet, and hc runs the member once its coordinator\'s pause is under way,',
            () {
              late List<String> folders;
              late List<(Object?, Object?)> given;
              late String backOn;

              setUpAll(() async {
                final renaming = world.renames.rename(
                  world.projectId,
                  'ruddlet',
                );
                await until(
                  () =>
                      world.chats.list.rowOf(coordinator.chatId)?.pausing ??
                      false,
                  what: 'its coordinator\'s pause',
                );
                run.complete();
                final name = await starting;
                await renaming;
                final member = world.chats.agents.chats.values
                    .singleWhere((chat) => chat.memberName == name)
                    .id!;
                await until(
                  () =>
                      world.foldersRunFor(member).length == 2 &&
                      (world.chats.agentOf(member)?.live ?? false),
                  what: 'the member back',
                );
                backOn = world.chats.agentOf(member)!.id;
                await world.chats.status(backOn, 'idle');
                await until(
                  () => world.chats.agents.waitingCount(member) == 0,
                  what: 'its task typed',
                );
                folders = world.foldersRunFor(member);
                given = [
                  for (final (into, words, _) in sends(world.chats.core))
                    if (words == 'Fix the parser') (into, words),
                ];
              });

              test(
                'then the member, stopped with its coordinator before its task went in, starts again in ruddlet.',
                () {
                  expect(folders, [
                    '${world.parent}/herdlet',
                    '${world.parent}/ruddlet',
                  ]);
                },
              );

              test('then its task goes in there, once (S696).', () {
                expect(given, [(backOn, 'Fix the parser')]);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
