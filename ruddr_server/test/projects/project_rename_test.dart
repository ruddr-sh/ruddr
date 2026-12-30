import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/line_marks.dart';
import 'package:ruddr_server/src/agents/found_agents.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';
import 'package:test/test.dart';

import '../agents/support/found_look.dart';
import '../grok/support/grok_records.dart';
import '../hc/support/fake_core.dart' show FakeHcError;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../units/support/half_made_git.dart';
import 'support/rename_world.dart';

/// A project's rename (S129; projects/p1 A; agents.md, Rename): its name
/// is its folder's, and the folder takes it in the same parent, its old
/// path left a link. Its agents pause first, after a land or a review in
/// it ends, and resume in the new folder as they ran; what Claude keeps by
/// the folder's path moves with it, each old place a link, and Claude's
/// and Codex's trust of it is carried; the project, its chats and its
/// repository's worktrees point there. A name that isn't a folder's, or is
/// taken, or an agent that can't pause, stops it before anything moves; a
/// step that fails puts back what moved, its agents resuming where they
/// were.
void main() {
  withServerpod('A project\'s rename', (builder, _) {
    /// The Grok session and the Antigravity conversation of S388's
    /// rename.
    const grokSession = 'c0ffee00-0000-4000-8000-000000000388';
    const agyConversation = 'c0ffee00-0000-4000-8000-00000000038a';

    /// What [rename] was refused with; null when it wasn't.
    Future<AgentException?> refusalOf(Future<Object?> Function() rename) async {
      try {
        await rename();
        return null;
      } on AgentException catch (error) {
        return error;
      }
    }

    group(
      'Given project herdlet, a git repository, '
      'with a Claude chat on claude-haiku-5-5 at low effort, reporting session "s129-claude", idle, '
      'Claude keeping a memory and a scratchpad for its folder, and trusting it in its config, '
      'and a Codex chat on gpt-6-luna at low effort, reporting thread "s129-codex", idle, '
      'Codex trusting the folder in its config.toml, among your comments and other tables,',
      () {
        late RenameWorld world;
        late AgentView claude;
        late AgentView codex;
        late String codexBefore;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          claude = await world.claude(
            session: 's129-claude',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          await File(
            '${world.claudeFolderOf(world.folder)}/memory/MEMORY.md',
          ).create(recursive: true);
          await File(
            '${world.claudeFolderOf(world.folder)}/memory/MEMORY.md',
          ).writeAsString('- The build runs on Fridays.\n');
          final notes = File(
            '${world.scratchpadsOf(world.folder)}/s129-claude/scratchpad/'
            'notes.md',
          );
          await notes.create(recursive: true);
          await notes.writeAsString('Half done.\n');
          await File(world.claudeConfig).writeAsString(
            const JsonEncoder.withIndent('  ').convert({
              'numStartups': 3,
              'projects': {
                world.folder: {
                  'allowedTools': <String>[],
                  'hasTrustDialogAccepted': true,
                },
                '/home/me/elsewhere': {'hasTrustDialogAccepted': false},
              },
            }),
          );
          codex = await world.codex(
            session: 's129-codex',
            model: 'gpt-6-luna',
            effort: 'low',
          );
          codexBefore =
              '# Yours, as you wrote it.\n'
              'model = "gpt-6-luna"\n'
              '\n'
              '[projects."${world.folder}"]\n'
              'trust_level = "trusted" # since the start\n'
              '\n'
              '[projects."/home/me/elsewhere"]\n'
              'trust_level = "untrusted"\n';
          await File(
            '${world.codexHome}/config.toml',
          ).writeAsString(codexBefore);
        });

        group('when you rename it to ruddlet,', () {
          late String renamed;
          late ProjectView answer;
          late List<String?> claudeRun;
          late List<String?> codexRun;
          late String? claudeTranscript;
          late (FileSystemEntityType, String?) folderLink;
          late (FileSystemEntityType, String?, String?) claudeFolder;
          late (FileSystemEntityType, String?, String?) scratchpads;
          late Map<String, Object?> claudeConfig;
          late String codexAfter;
          late List<(String, String?, bool?)> told;

          setUpAll(() async {
            renamed = '${world.parent}/ruddlet';
            answer = await world.renames.rename(world.projectId, 'ruddlet');
            final claudeArgv = world.chats.runsOf(claude.chatId).last;
            claudeRun = [
              world.foldersRunFor(claude.chatId).last,
              RenameWorld.valueAfter(claudeArgv, '--model'),
              RenameWorld.valueAfter(claudeArgv, '--effort'),
              RenameWorld.valueAfter(claudeArgv, '--resume'),
            ];
            final codexArgv = world.chats.runsOf(codex.chatId).last;
            codexRun = [
              world.foldersRunFor(codex.chatId).last,
              RenameWorld.valueAfter(codexArgv, '-m'),
              codexArgv
                  .where((arg) => arg.startsWith('model_reasoning_effort='))
                  .firstOrNull,
              codexArgv.sublist(codexArgv.length - 4).join(' '),
            ];
            await until(
              () => world.chats.resumedAgentOf(claude) != null,
            );
            final loaded = world
                .chats
                .agents
                .gateway
                .terminals[world.chats.resumedAgentOf(claude)!.id]!
                .labels['ruddr.s.s129-claude'];
            claudeTranscript = loaded == null
                ? null
                : (jsonDecode(loaded) as Map)['path'] as String;
            folderLink = (
              FileSystemEntity.typeSync(world.folder, followLinks: false),
              await Link(world.folder).target(),
            );
            final oldClaude = world.claudeFolderOf(world.folder);
            final newClaude = world.claudeFolderOf(renamed);
            claudeFolder = (
              FileSystemEntity.typeSync(newClaude, followLinks: false),
              await File('$newClaude/memory/MEMORY.md').readAsString(),
              await Link(oldClaude).target(),
            );
            final oldPads = world.scratchpadsOf(world.folder);
            final newPads = world.scratchpadsOf(renamed);
            scratchpads = (
              FileSystemEntity.typeSync(newPads, followLinks: false),
              await File(
                '$newPads/s129-claude/scratchpad/notes.md',
              ).readAsString(),
              await Link(oldPads).target(),
            );
            claudeConfig =
                jsonDecode(await File(world.claudeConfig).readAsString())
                    as Map<String, Object?>;
            codexAfter = await File(
              '${world.codexHome}/config.toml',
            ).readAsString();
            // The stream tells what's kept a moment after.
            await until(
              () => world.events.any(
                (event) =>
                    event.project?.name == 'ruddlet' &&
                    event.project?.renaming == null,
              ),
            );
            told = [
              for (final event in world.events)
                if (event.project case final project?
                    when project.id == world.projectId)
                  (
                    project.name,
                    project.renaming?.name,
                    project.renaming?.waiting,
                  ),
            ];
          });

          test(
            'then its Claude agent comes back in ruddlet, on claude-haiku-5-5 at low effort, on session "s129-claude".',
            () {
              expect(claudeRun, [
                renamed,
                'claude-haiku-5-5',
                'low',
                's129-claude',
              ]);
            },
          );

          test(
            'then that agent loads its session from Claude\'s folder for ruddlet, where its transcript moved.',
            () {
              expect(
                (
                  claudeTranscript,
                  File(claudeTranscript!).readAsStringSync().contains(
                    'end-s129-claude',
                  ),
                ),
                ('${world.claudeFolderOf(renamed)}/s129-claude.jsonl', true),
              );
            },
          );

          test(
            'then its Codex agent comes back in ruddlet, on gpt-6-luna at low effort, on thread "s129-codex", told to run in ruddlet.',
            () {
              expect(codexRun, [
                renamed,
                'gpt-6-luna',
                'model_reasoning_effort=low',
                '-C $renamed resume s129-codex',
              ]);
            },
          );

          test('then herdlet is a link to ruddlet.', () {
            expect(folderLink, (FileSystemEntityType.link, renamed));
          });

          test(
            'then Claude\'s folder for the project, with its memory, is ruddlet\'s, and herdlet\'s links to it.',
            () {
              expect(claudeFolder, (
                FileSystemEntityType.directory,
                '- The build runs on Fridays.\n',
                world.claudeFolderOf(renamed),
              ));
            },
          );

          test(
            'then Claude\'s scratchpads for the project, with their notes, are ruddlet\'s, and herdlet\'s link to them.',
            () {
              expect(scratchpads, (
                FileSystemEntityType.directory,
                'Half done.\n',
                world.scratchpadsOf(renamed),
              ));
            },
          );

          test(
            'then Claude\'s config trusts ruddlet with herdlet\'s settings, herdlet\'s entry and the rest kept.',
            () {
              expect(claudeConfig, {
                'numStartups': 3,
                'projects': {
                  world.folder: {
                    'allowedTools': <String>[],
                    'hasTrustDialogAccepted': true,
                  },
                  '/home/me/elsewhere': {'hasTrustDialogAccepted': false},
                  renamed: {
                    'allowedTools': <String>[],
                    'hasTrustDialogAccepted': true,
                  },
                },
              });
            },
          );

          test(
            'then Codex\'s config.toml ends with a table trusting ruddlet as herdlet\'s does, the rest of it byte for byte.',
            () {
              expect(
                codexAfter,
                '$codexBefore'
                '\n'
                '[projects."$renamed"]\n'
                'trust_level = "trusted"\n',
              );
            },
          );

          test(
            'then the rename answers the project as ruddlet, at its new folder, no longer renaming.',
            () {
              expect(
                (answer.name, answer.folder, answer.renaming),
                ('ruddlet', renamed, null),
              );
            },
          );

          test(
            'then the projects\' stream told it renaming to ruddlet, then named ruddlet while it renamed, then renamed.',
            () {
              expect(told, [
                ('herdlet', 'ruddlet', false),
                ('ruddlet', 'ruddlet', false),
                ('ruddlet', null, null),
              ]);
            },
          );
        });
      },
    );

    group(
      'Given project herdlet, a git repository, with a Grok chat on gpt-6-luna at low effort, reporting session $grokSession, idle, Grok\'s record of it naming herdlet, '
      'and an Antigravity chat on gemini-4-hydrogen at low effort, reporting conversation $agyConversation, idle, agy\'s summary of it naming herdlet,',
      () {
        late RenameWorld world;
        late AgentView grok;
        late AgentView antigravity;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          grok = await world.grok(
            session: grokSession,
            model: 'gpt-6-luna',
            effort: 'low',
          );
          antigravity = await world.antigravity(
            session: agyConversation,
            model: 'gemini-4-hydrogen',
            effort: 'low',
          );
        });

        group('when you rename it to ruddlet,', () {
          late String renamed;
          late List<String?> grokRun;
          late List<String?> antigravityRun;
          late (String?, String?) named;
          late String reached;

          setUpAll(() async {
            renamed = '${world.parent}/ruddlet';
            await world.renames.rename(world.projectId, 'ruddlet');
            await until(
              () =>
                  world.chats.resumedAgentOf(grok) != null &&
                  world.chats.resumedAgentOf(antigravity) != null,
            );
            grokRun = [
              world.foldersRunFor(grok.chatId).last,
              RenameWorld.valueAfter(
                world.chats.runsOf(grok.chatId).last,
                '--resume',
              ),
            ];
            antigravityRun = [
              world.foldersRunFor(antigravity.chatId).last,
              RenameWorld.valueAfter(
                world.chats.runsOf(antigravity.chatId).last,
                '--conversation',
              ),
            ];
            final outside = world.chats.agents.outside!;
            named = (
              await outside.folderOf(AgentKind.grok, grokSession),
              await outside.folderOf(AgentKind.antigravity, agyConversation),
            );
            reached = await Directory(named.$1!).resolveSymbolicLinks();
          });

          test(
            'then its Grok agent comes back in ruddlet, on session $grokSession.',
            () {
              expect(grokRun, [renamed, grokSession]);
            },
          );

          test(
            'then its Antigravity agent comes back in ruddlet, on conversation $agyConversation.',
            () {
              expect(antigravityRun, [renamed, agyConversation]);
            },
          );

          test(
            'then Grok\'s record and agy\'s summary still name herdlet, as each program keeps its own.',
            () {
              expect(named, (world.folder, world.folder));
            },
          );

          test(
            'then herdlet, where Grok runs its session, reaches ruddlet.',
            () {
              expect(reached, renamed);
            },
          );
        });
      },
    );

    group(
      'Given project herdlet whose coordinator, a Claude chat reporting session "s129-lead", idle, '
      'has a member in the implementer role reporting session "s129-member", idle, in the worktree of branch light beside it, herdlet-light,',
      () {
        late RenameWorld world;
        late AgentView coordinator;
        late AgentView member;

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
          member = await world.member(
            coordinator,
            role: 'implementer',
            task: 'Fix the parser',
            session: 's129-member',
            worktree: 'light',
          );
        });

        group('when you rename it to ruddlet,', () {
          late String renamed;
          late List<(int, String?)> runs;
          late List<Object?> back;
          late bool? leadBackAtMembersResume;

          setUpAll(() async {
            renamed = '${world.parent}/ruddlet';
            // Whether its coordinator was back, in a terminal and no
            // longer resuming, as its member's resume began.
            leadBackAtMembersResume = null;
            final marks = world.chats.agents.chatChanges.listen((change) {
              final chat = change.chat;
              if (chat.id == member.chatId &&
                  world.chats.stateOf(member.chatId).resuming) {
                final lead = world.chats.stateOf(coordinator.chatId);
                leadBackAtMembersResume ??=
                    !lead.resuming &&
                    lead.pausedAt == null &&
                    world.chats.resumedAgentOf(coordinator) != null;
              }
            });
            addTearDown(marks.cancel);
            final before = world.runsUnder({
              coordinator.chatId,
              member.chatId,
            }).length;
            await world.renames.rename(world.projectId, 'ruddlet');
            runs = world
                .runsUnder({coordinator.chatId, member.chatId})
                .skip(before)
                .toList();
            await until(
              () =>
                  world.chats.resumedAgentOf(coordinator) != null &&
                  world.chats.resumedAgentOf(member) != null,
            );
            back = [
              world.foldersRunFor(coordinator.chatId).last,
              RenameWorld.valueAfter(
                world.chats.runsOf(coordinator.chatId).last,
                '--resume',
              ),
              world.foldersRunFor(member.chatId).last,
              RenameWorld.valueAfter(
                world.chats.runsOf(member.chatId).last,
                '--resume',
              ),
            ];
          });

          test(
            'then the coordinator comes back in ruddlet and its member in herdlet-light, each on its session.',
            () {
              expect(back, [
                renamed,
                's129-lead',
                '${world.parent}/herdlet-light',
                's129-member',
              ]);
            },
          );

          test(
            'then its member\'s resume begins only once its coordinator is back.',
            () {
              expect(leadBackAtMembersResume, isTrue);
            },
          );

          test(
            'then the coordinator comes back first, and its member under its new terminal.',
            () {
              expect(runs, [
                (coordinator.chatId, null),
                (
                  member.chatId,
                  world.chats.resumedAgentOf(coordinator)!.id,
                ),
              ]);
            },
          );
        });
      },
    );

    group(
      'Given project herdlet with a Claude chat in its folder herdlet/notes, idle, reporting session "s129-inside", '
      'its transcript in Claude\'s folder for herdlet/notes,',
      () {
        late RenameWorld world;
        late AgentView claude;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          await Directory('${world.folder}/notes').create();
          claude = await world.claude(
            session: 's129-inside',
            model: 'claude-haiku-5-5',
            effort: 'low',
            cwd: '${world.folder}/notes',
          );
        });

        group('when you rename it to ruddlet,', () {
          late String renamed;
          late List<Object?> back;

          setUpAll(() async {
            renamed = '${world.parent}/ruddlet';
            await world.renames.rename(world.projectId, 'ruddlet');
            back = [
              world.foldersRunFor(claude.chatId).last,
              RenameWorld.valueAfter(
                world.chats.runsOf(claude.chatId).last,
                '--resume',
              ),
              world.chats.chatOf(claude.chatId).cwd,
              await File(
                '${world.claudeFolderOf('$renamed/notes')}/s129-inside.jsonl',
              ).exists(),
            ];
          });

          test(
            'then it comes back in ruddlet/notes on its session, its chat there, its transcript in Claude\'s folder for ruddlet/notes.',
            () {
              expect(back, [
                '$renamed/notes',
                's129-inside',
                '$renamed/notes',
                true,
              ]);
            },
          );
        });
      },
    );

    group(
      'Given project herdlet, a git repository with a linked worktree in its folder, .ruddr/review-s1, '
      'and one beside it, herdlet-light,',
      () {
        late RenameWorld world;
        late String light;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          light = '${world.parent}/herdlet-light';
          await RenameWorld.git(world.folder, [
            'worktree',
            'add',
            '-q',
            '--detach',
            '.ruddr/review-s1',
          ]);
          await RenameWorld.git(world.folder, [
            'worktree',
            'add',
            '-q',
            '--detach',
            light,
          ]);
        });

        group(
          'when you rename it to ruddlet, and then herdlet\'s link is gone,',
          () {
            late String renamed;
            late ProcessResult beside;
            late ProcessResult inside;
            late String listed;
            late String? gitDir;

            setUpAll(() async {
              renamed = '${world.parent}/ruddlet';
              await world.renames.rename(world.projectId, 'ruddlet');
              await Link(world.folder).delete();
              beside = await Process.run('git', [
                '-C',
                light,
                'status',
                '--short',
                '--branch',
              ]);
              inside = await Process.run('git', [
                '-C',
                '$renamed/.ruddr/review-s1',
                'status',
                '--short',
                '--branch',
              ]);
              listed = await RenameWorld.git(renamed, [
                'worktree',
                'list',
                '--porcelain',
              ]);
              gitDir = (await world.projects.project(world.projectId)).gitDir;
            });

            test('then git works in the worktree beside it.', () {
              expect(
                (beside.exitCode, '${beside.stdout}'.trim()),
                (0, '## HEAD (no branch)'),
              );
            });

            test(
              'then git works in the worktree that moved with it, at its new path.',
              () {
                expect(
                  (inside.exitCode, '${inside.stdout}'.trim()),
                  (0, '## HEAD (no branch)'),
                );
              },
            );

            test('then the repository lists each worktree where it is.', () {
              expect(
                [
                  for (final line in listed.split('\n'))
                    if (line.startsWith('worktree ')) line.substring(9),
                ],
                [renamed, light, '$renamed/.ruddr/review-s1'],
              );
            });

            test('then the project\'s git directory is ruddlet\'s.', () {
              expect(gitDir, '$renamed/.git');
            });
          },
        );
      },
    );

    group(
      'Given project herdlet, a git repository with a linked worktree beside it, herdlet-light, and the server\'s work running there,',
      () {
        late RenameWorld world;
        late HalfMadeGit git;
        late Completer<void> land;

        setUp(() async {
          git = await HalfMadeGit.make();
          world = await RenameWorld.start(
            builder,
            name: 'herdlet',
            git: git.path,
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

        test(
          'when you rename it to ruddlet, and another program half makes a worktree as it begins, whole once git died on it, '
          'then the rename waits for the work in herdlet-light (S703).',
          () async {
            final half = '${world.folder}/.git/worktrees/theirs';
            final renaming = world.renames.rename(
              world.projectId,
              'ruddlet',
              underWay: () {
                Directory(half).createSync();
                File('$half/locked').writeAsStringSync('initializing\n');
                File('$half/gitdir').writeAsStringSync('/nowhere/.git\n');
                File('$half/commondir').writeAsStringSync('');
              },
            );
            await until(() => git.died.isNotEmpty, what: 'git dying on it');
            await File('$half/commondir').writeAsString('../..\n');
            FileSystemEntityType folder() =>
                FileSystemEntity.typeSync(world.folder, followLinks: false);
            await until(
              () =>
                  folder() == FileSystemEntityType.link ||
                  world.events.any(
                    (event) => event.project?.renaming?.waitsFor != null,
                  ),
              what: 'the rename waiting for the work, or moving the folder',
            );
            final meanwhile = folder();
            land.complete();
            await renaming;

            expect(meanwhile, FileSystemEntityType.directory);
          },
        );
      },
    );

    group(
      'Given project herdlet with a Claude chat in it, idle, reporting session "s129-stays", '
      'a folder ruddlet beside it, and Claude\'s folder for ruddlet2, from a session there before,',
      () {
        late RenameWorld world;
        late AgentView claude;

        setUp(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          claude = await world.claude(
            session: 's129-stays',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          await Directory('${world.parent}/ruddlet').create();
          await Directory(
            world.claudeFolderOf('${world.parent}/ruddlet2'),
          ).create(recursive: true);
        });

        /// The refusal, and what stands after it: the folder's kind, the
        /// project's name, and whether its agent runs, unpaused.
        Future<(AgentErrorKind?, String?, FileSystemEntityType, String, bool)>
        refusedRenaming(String name) async {
          final error = await refusalOf(
            () => world.renames.rename(world.projectId, name),
          );
          return (
            error?.kind,
            error?.message,
            FileSystemEntity.typeSync(world.folder, followLinks: false),
            (await world.projects.project(world.projectId)).name,
            (world.chats.agentOf(claude.chatId)?.live ?? false) &&
                world.chats.stateOf(claude.chatId).pausedAt == null,
          );
        }

        test(
          'when you rename it to ruddlet, '
          'then you read that a folder of that name is there, and to pick another.',
          () async {
            final error = await refusalOf(
              () => world.renames.rename(world.projectId, 'ruddlet'),
            );

            expect(
              error?.says,
              'There\'s a folder named ruddlet there already. Pick another '
              'name.',
            );
          },
        );

        test(
          'when you rename it to ruddlet, '
          'then it\'s refused as taken, nothing moved and its agent running.',
          () async {
            expect(await refusedRenaming('ruddlet'), (
              AgentErrorKind.invalid,
              'nothing moved: ${world.parent}/ruddlet is there already',
              FileSystemEntityType.directory,
              'herdlet',
              true,
            ));
          },
        );

        test(
          'when you rename it to one/two, '
          'then it\'s refused as no folder\'s name, nothing moved and its agent running.',
          () async {
            expect(await refusedRenaming('one/two'), (
              AgentErrorKind.invalid,
              'a folder\'s name has no / in it: one/two',
              FileSystemEntityType.directory,
              'herdlet',
              true,
            ));
          },
        );

        test(
          'when you rename it to .., '
          'then it\'s refused as no folder\'s name, nothing moved and its agent running.',
          () async {
            expect(await refusedRenaming('..'), (
              AgentErrorKind.invalid,
              '.. is no folder\'s name',
              FileSystemEntityType.directory,
              'herdlet',
              true,
            ));
          },
        );

        test(
          'when you rename it to .ruddlet, '
          'then it\'s refused as hidden, nothing moved and its agent running.',
          () async {
            expect(await refusedRenaming('.ruddlet'), (
              AgentErrorKind.invalid,
              'a project\'s folder isn\'t hidden: .ruddlet',
              FileSystemEntityType.directory,
              'herdlet',
              true,
            ));
          },
        );

        test(
          'when you rename it to ruddlet2, '
          'then it\'s refused as taken by Claude\'s folder, nothing moved and its agent running.',
          () async {
            expect(await refusedRenaming('ruddlet2'), (
              AgentErrorKind.invalid,
              'nothing moved: '
                  '${world.claudeFolderOf('${world.parent}/ruddlet2')}, '
                  'Claude\'s folder for a path under ${world.parent}/ruddlet2, '
                  'is there already',
              FileSystemEntityType.directory,
              'herdlet',
              true,
            ));
          },
        );

        test(
          'when you rename it to a blank name, '
          'then it\'s refused as empty, nothing moved and its agent running.',
          () async {
            expect(await refusedRenaming('   '), (
              AgentErrorKind.invalid,
              'a project\'s name is its folder\'s, and can\'t be empty',
              FileSystemEntityType.directory,
              'herdlet',
              true,
            ));
          },
        );
      },
    );

    group(
      'Given project herdlet, and Claude\'s folders of two sessions you ran outside Ruddr, '
      'one in herdlet/docs and one in herdlet-app2 beside it, '
      'whose names both start as herdlet\'s folder\'s does, each transcript naming its folder,',
      () {
        late RenameWorld world;
        late String docs;
        late String beside;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          docs = '${world.folder}/docs';
          beside = '${world.parent}/herdlet-app2';
          for (final (folder, session) in [
            (docs, 's129-docs'),
            (beside, 's129-beside'),
          ]) {
            await Directory(folder).create(recursive: true);
            final transcript = File(
              '${world.claudeFolderOf(folder)}/$session.jsonl',
            );
            await transcript.create(recursive: true);
            await transcript.writeAsString(
              '${jsonEncode({'type': 'user', 'cwd': folder, 'sessionId': session})}\n',
            );
          }
        });

        group('when you rename it to ruddlet,', () {
          late String renamed;
          late List<Object?> moved;
          late List<Object?> stayed;

          setUpAll(() async {
            renamed = '${world.parent}/ruddlet';
            await world.renames.rename(world.projectId, 'ruddlet');
            final newDocs = world.claudeFolderOf('$renamed/docs');
            moved = [
              await File('$newDocs/s129-docs.jsonl').exists(),
              await Link(world.claudeFolderOf(docs)).target(),
            ];
            stayed = [
              FileSystemEntity.typeSync(
                world.claudeFolderOf(beside),
                followLinks: false,
              ),
              await File(
                '${world.claudeFolderOf(beside)}/s129-beside.jsonl',
              ).exists(),
            ];
          });

          test(
            'then Claude\'s folder for herdlet/docs is ruddlet/docs\'s, its transcript in it, and its old name links to it.',
            () {
              expect(moved, [true, world.claudeFolderOf('$renamed/docs')]);
            },
          );

          test(
            'then Claude\'s folder for herdlet-app2 stays where it is, a folder with its transcript.',
            () {
              expect(stayed, [FileSystemEntityType.directory, true]);
            },
          );
        });
      },
    );

    group(
      'Given project herdlet with a Claude chat in it, idle, reporting session "s129-ready", '
      'and a Codex chat, reporting thread "s129-blocked", blocked on its own dialog,',
      () {
        late RenameWorld world;
        late AgentView claude;
        late AgentView codex;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          claude = await world.claude(
            session: 's129-ready',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          codex = await world.codex(
            session: 's129-blocked',
            model: 'gpt-6-luna',
            effort: 'low',
          );
          await world.chats.status(codex.id, 'blocked');
        });

        group('when you rename it to ruddlet,', () {
          late AgentException? error;
          late List<Object?> after;

          setUpAll(() async {
            error = await refusalOf(
              () => world.renames.rename(world.projectId, 'ruddlet'),
            );
            after = [
              FileSystemEntity.typeSync(world.folder, followLinks: false),
              FileSystemEntity.typeSync(
                '${world.parent}/ruddlet',
                followLinks: false,
              ),
              for (final agent in [claude, codex])
                (world.chats.agentOf(agent.chatId)?.live ?? false) &&
                    world.chats.stateOf(agent.chatId).pausedAt == null,
              (await world.projects.view(world.projectId)).renaming,
            ];
          });

          test(
            'then it\'s refused as blocked, naming the Codex chat\'s dialog.',
            () {
              expect(
                (error?.kind, error?.message),
                (
                  AgentErrorKind.blocked,
                  'nothing paused: answer it first · chat ${codex.chatId} is '
                      'blocked on its own dialog',
                ),
              );
            },
          );

          test(
            'then nothing moved or paused, its view no longer renaming: herdlet is a folder, there\'s no ruddlet, and both agents run.',
            () {
              expect(after, [
                FileSystemEntityType.directory,
                FileSystemEntityType.notFound,
                true,
                true,
                null,
              ]);
            },
          );
        });
      },
    );

    group(
      'Given project herdlet with a Claude chat in it, idle, reporting session "s129-paused", '
      'and another in it, idle, that reports no session, an agent\'s pause giving up on one at once,',
      () {
        late RenameWorld world;
        late AgentView claude;
        late AgentView silent;

        setUpAll(() async {
          world = await RenameWorld.start(
            builder,
            name: 'herdlet',
            sessionWithin: Duration.zero,
          );
          claude = await world.claude(
            session: 's129-paused',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          silent = await world.chats.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: world.folder),
          );
          await until(
            () => world.chats.agents.agents.containsKey(silent.id),
            what: 'its agent',
          );
          await world.chats.status(silent.id, 'idle');
        });

        group('when you rename it to ruddlet,', () {
          late AgentException? error;
          late List<Object?> after;

          setUpAll(() async {
            error = await refusalOf(
              () => world.renames.rename(world.projectId, 'ruddlet'),
            );
            after = [
              FileSystemEntity.typeSync(world.folder, followLinks: false),
              FileSystemEntity.typeSync(
                '${world.parent}/ruddlet',
                followLinks: false,
              ),
              world.foldersRunFor(claude.chatId).last,
              RenameWorld.valueAfter(
                world.chats.runsOf(claude.chatId).last,
                '--resume',
              ),
            ];
          });

          test(
            'then it\'s refused as stopped, naming the chat that didn\'t pause.',
            () {
              expect(
                (error?.kind, error?.message),
                (
                  AgentErrorKind.stopped,
                  'chat ${silent.chatId} didn\'t pause',
                ),
              );
            },
          );

          test(
            'then nothing moved, and its other agent, paused for it, comes back in herdlet on its session.',
            () {
              expect(after, [
                FileSystemEntityType.directory,
                FileSystemEntityType.notFound,
                world.folder,
                's129-paused',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given project herdlet with a Codex chat in it, idle, with no message yet, so it reports no session, an agent\'s pause giving up on one at once,',
      () {
        late RenameWorld world;
        late AgentView codex;

        setUp(() async {
          world = await RenameWorld.start(
            builder,
            name: 'herdlet',
            sessionWithin: Duration.zero,
          );
          codex = await world.chats.agents.launch(
            LaunchRequest(kind: AgentKind.codex, cwd: world.folder),
          );
          await until(
            () => world.chats.agents.agents.containsKey(codex.id),
            what: 'its agent',
          );
          await world.chats.status(codex.id, 'idle');
        });

        test(
          'when you rename it to ruddlet, '
          'then its agent begins a new session in ruddlet (S770).',
          () async {
            await world.renames.rename(world.projectId, 'ruddlet');
            await until(
              () => world.chats.runsOf(codex.chatId).length == 2,
              what: 'its agent back',
            );

            expect(
              (
                world.foldersRunFor(codex.chatId).last,
                LaunchRecipe.resumedIn(
                  AgentKind.codex,
                  world.chats.runsOf(codex.chatId).last,
                ),
              ),
              ('${world.parent}/ruddlet', null),
            );
          },
        );
      },
    );

    group(
      'Given project herdlet with a Claude chat in it on claude-haiku-5-5 at low effort, idle, reporting session "s129-back", '
      'Claude keeping a memory for its folder, and Claude\'s config not JSON as it\'s read,',
      () {
        late RenameWorld world;
        late AgentView claude;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          claude = await world.claude(
            session: 's129-back',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          final memory = File(
            '${world.claudeFolderOf(world.folder)}/memory/MEMORY.md',
          );
          await memory.create(recursive: true);
          await memory.writeAsString('- Keep it short.\n');
          await File(world.claudeConfig).writeAsString('{"projects": {');
        });

        group('when you rename it to ruddlet,', () {
          late String renamed;
          late AgentException? error;
          late List<Object?> folders;
          late List<String?> claudeRun;
          late (String, String, String) project;

          setUpAll(() async {
            renamed = '${world.parent}/ruddlet';
            error = await refusalOf(
              () => world.renames.rename(world.projectId, 'ruddlet'),
            );
            final oldClaude = world.claudeFolderOf(world.folder);
            folders = [
              FileSystemEntity.typeSync(world.folder, followLinks: false),
              FileSystemEntity.typeSync(renamed, followLinks: false),
              FileSystemEntity.typeSync(oldClaude, followLinks: false),
              await File('$oldClaude/memory/MEMORY.md').readAsString(),
              FileSystemEntity.typeSync(
                world.claudeFolderOf(renamed),
                followLinks: false,
              ),
            ];
            final argv = world.chats.runsOf(claude.chatId).last;
            claudeRun = [
              world.foldersRunFor(claude.chatId).last,
              RenameWorld.valueAfter(argv, '--resume'),
            ];
            final kept = await world.projects.project(world.projectId);
            project = (
              kept.name,
              kept.folder,
              world.chats.chatOf(claude.chatId).cwd,
            );
          });

          test(
            'then it\'s refused as failed, Claude\'s config named, nothing moved.',
            () {
              expect(
                (
                  error?.kind,
                  error?.message.startsWith(
                    'nothing moved: ${world.claudeConfig} isn\'t JSON as it '
                    'is now: ',
                  ),
                ),
                (AgentErrorKind.failed, true),
              );
            },
          );

          test(
            'then herdlet is its folder again and there\'s no ruddlet, Claude\'s folder for herdlet back with its memory and none for ruddlet.',
            () {
              expect(folders, [
                FileSystemEntityType.directory,
                FileSystemEntityType.notFound,
                FileSystemEntityType.directory,
                '- Keep it short.\n',
                FileSystemEntityType.notFound,
              ]);
            },
          );

          test(
            'then its Claude agent comes back in herdlet on session "s129-back".',
            () {
              expect(claudeRun, [world.folder, 's129-back']);
            },
          );

          test('then the project and its chat stay at herdlet.', () {
            expect(project, ('herdlet', world.folder, world.folder));
          });
        });
      },
    );

    group(
      'Given project herdlet with a Claude chat in it, idle, reporting session "s129-undo", '
      'Claude trusting its folder in its config, and Codex\'s config.toml there but unreadable,',
      () {
        late RenameWorld world;
        late AgentView claude;
        late String configBefore;
        late String codexConfig;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          claude = await world.claude(
            session: 's129-undo',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          configBefore = const JsonEncoder.withIndent('  ').convert({
            'projects': {
              world.folder: {'hasTrustDialogAccepted': true},
            },
          });
          await File(world.claudeConfig).writeAsString(configBefore);
          codexConfig = '${world.codexHome}/config.toml';
          await File(codexConfig).writeAsString('model = "gpt-6-luna"\n');
          final locked = await Process.run('chmod', ['000', codexConfig]);
          if (locked.exitCode != 0) throw StateError('${locked.stderr}');
          addTearDown(() => Process.run('chmod', ['600', codexConfig]));
        });

        group('when you rename it to ruddlet,', () {
          late AgentException? error;
          late String configAfter;
          late List<Object?> back;

          setUpAll(() async {
            error = await refusalOf(
              () => world.renames.rename(world.projectId, 'ruddlet'),
            );
            configAfter = await File(world.claudeConfig).readAsString();
            back = [
              FileSystemEntity.typeSync(world.folder, followLinks: false),
              FileSystemEntity.typeSync(
                world.claudeFolderOf(world.folder),
                followLinks: false,
              ),
              world.foldersRunFor(claude.chatId).last,
              RenameWorld.valueAfter(
                world.chats.runsOf(claude.chatId).last,
                '--resume',
              ),
            ];
          });

          test(
            'then it\'s refused as failed, naming Codex\'s config.toml, nothing moved.',
            () {
              expect(
                (
                  error?.kind,
                  error?.message.startsWith('nothing moved: '),
                  error?.message.contains(codexConfig),
                ),
                (AgentErrorKind.failed, true, true),
              );
            },
          );

          test(
            'then Claude\'s config is as it was, byte for byte, its entry for ruddlet taken back.',
            () {
              expect(configAfter, configBefore);
            },
          );

          test(
            'then herdlet and Claude\'s folder for it are folders again, and its Claude agent comes back in herdlet on its session.',
            () {
              expect(back, [
                FileSystemEntityType.directory,
                FileSystemEntityType.directory,
                world.folder,
                's129-undo',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given project herdlet with a Claude chat in it, idle, reporting session "s129-waits", '
      'and the server\'s work running in a worktree inside its folder, as a land\'s in its coordinator\'s worktree,',
      () {
        late RenameWorld world;
        late AgentView claude;
        late Completer<void> land;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          claude = await world.claude(
            session: 's129-waits',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          land = Completer<void>();
          addTearDown(() {
            if (!land.isCompleted) land.complete();
          });
          final worktree = '${world.folder}/.ruddr/scratch/s1-wt';
          await Directory(worktree).create(recursive: true);
          unawaited(
            world.work.run(
              worktree,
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
              final renaming = world.renames.rename(world.projectId, 'ruddlet');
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
      'Given project herdlet, Claude and Codex trusting its folder in their configs, '
      'and each keeping ruddlet\'s as untrusted, from before,',
      () {
        late RenameWorld world;
        late String claudeBefore;
        late String codexBefore;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          claudeBefore = const JsonEncoder.withIndent('  ').convert({
            'projects': {
              world.folder: {'hasTrustDialogAccepted': true},
              '${world.parent}/ruddlet': {'hasTrustDialogAccepted': false},
            },
          });
          await File(world.claudeConfig).writeAsString(claudeBefore);
          codexBefore =
              '[projects."${world.folder}"]\n'
              'trust_level = "trusted"\n'
              '\n'
              '[projects."${world.parent}/ruddlet"]\n'
              'trust_level = "untrusted"\n';
          await File(
            '${world.codexHome}/config.toml',
          ).writeAsString(codexBefore);
        });

        group('when you rename it to ruddlet,', () {
          late List<String> after;

          setUpAll(() async {
            await world.renames.rename(world.projectId, 'ruddlet');
            after = [
              await File(world.claudeConfig).readAsString(),
              await File('${world.codexHome}/config.toml').readAsString(),
            ];
          });

          test(
            'then each config is as it was, byte for byte, ruddlet\'s own entry kept.',
            () {
              expect(after, [claudeBefore, codexBefore]);
            },
          );
        });
      },
    );

    group(
      'Given project herdlet, Codex trusting its folder in its config.toml, '
      'which shows a trust table for it as an example in its multi-line developer instructions,',
      () {
        late RenameWorld world;
        late String before;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          before =
              'developer_instructions = """\n'
              'Trust a folder as this does:\n'
              '[projects."${world.folder}"]\n'
              'trust_level = "trusted"\n'
              '"""\n'
              '\n'
              '[projects."${world.folder}"]\n'
              'trust_level = "trusted"\n';
          await File('${world.codexHome}/config.toml').writeAsString(before);
        });

        group('when you rename it to ruddlet,', () {
          late String after;

          setUpAll(() async {
            await world.renames.rename(world.projectId, 'ruddlet');
            after = await File(
              '${world.codexHome}/config.toml',
            ).readAsString();
          });

          test(
            'then Codex\'s config.toml is as it was, byte for byte, with ruddlet\'s trust table added at its end.',
            () {
              expect(
                after,
                '$before\n'
                '[projects."${world.parent}/ruddlet"]\n'
                'trust_level = "trusted"\n',
              );
            },
          );
        });
      },
    );

    group(
      'Given project herdlet with a Claude chat in it, idle, reporting session "s129-refused", '
      'the team\'s settings naming how herdlet lands, and hc refusing to run anything in ruddlet,',
      () {
        late RenameWorld world;
        late AgentView claude;
        late String settings;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          claude = await world.claude(
            session: 's129-refused',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          settings = 'projects:\n  herdlet: { branch: projects }\n';
          await File(world.teamSettings).writeAsString(settings);
          final answer = world.chats.core.onCall;
          world.chats.core.onCall = (method, params) {
            if (method == 'terminal.run' &&
                params['cwd'] == '${world.parent}/ruddlet') {
              throw FakeHcError('spawn_failed', 'no runs in ruddlet');
            }
            return answer(method, params);
          };
          addTearDown(() => world.chats.core.onCall = answer);
        });

        group('when you rename it to ruddlet,', () {
          late AgentException? error;
          late List<Object?> folders;
          late List<Object?> kept;
          late List<Object?> agent;

          setUpAll(() async {
            error = await refusalOf(
              () => world.renames.rename(world.projectId, 'ruddlet'),
            );
            folders = [
              FileSystemEntity.typeSync(world.folder, followLinks: false),
              FileSystemEntity.typeSync(
                '${world.parent}/ruddlet',
                followLinks: false,
              ),
            ];
            final project = await world.projects.project(world.projectId);
            kept = [
              project.name,
              project.folder,
              world.chats.chatOf(claude.chatId).cwd,
              await File(world.teamSettings).readAsString(),
            ];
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
            'then it\'s refused as failed, naming the chat that didn\'t resume in ruddlet.',
            () {
              expect(
                (
                  error?.kind,
                  error?.message.startsWith(
                    'nothing moved: chat ${claude.chatId} didn\'t resume in '
                    '${world.parent}/ruddlet: ',
                  ),
                ),
                (AgentErrorKind.failed, true),
              );
            },
          );

          test(
            'then herdlet is its folder again, and there\'s no ruddlet.',
            () {
              expect(folders, [
                FileSystemEntityType.directory,
                FileSystemEntityType.notFound,
              ]);
            },
          );

          test(
            'then the project, its chat and the team\'s settings stay at herdlet, the settings byte for byte.',
            () {
              expect(kept, ['herdlet', world.folder, world.folder, settings]);
            },
          );

          test(
            'then its Claude agent comes back in herdlet on session "s129-refused".',
            () {
              expect(agent, [null, world.folder, 's129-refused']);
            },
          );
        });
      },
    );

    group(
      'Given project herdlet with two Claude chats in it, idle, reporting sessions "s129-one" and "s129-two", '
      'and hc refusing to run chat two\'s agent in ruddlet,',
      () {
        late RenameWorld world;
        late AgentView one;
        late AgentView two;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          one = await world.claude(
            session: 's129-one',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          two = await world.claude(
            session: 's129-two',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          final answer = world.chats.core.onCall;
          world.chats.core.onCall = (method, params) {
            if (method == 'terminal.run' &&
                params['cwd'] == '${world.parent}/ruddlet' &&
                (params['labels'] as Map?)?['ruddr.chat'] == '${two.chatId}') {
              throw FakeHcError('spawn_failed', 'no runs of chat two here');
            }
            return answer(method, params);
          };
          addTearDown(() => world.chats.core.onCall = answer);
        });

        group(
          'when you rename it to ruddlet, and chat one\'s agent, back in ruddlet, reports its session and is idle,',
          () {
            late AgentException? error;
            late List<String> oneRan;
            late List<Object?> back;

            setUpAll(() async {
              final renamed = '${world.parent}/ruddlet';
              final renaming = refusalOf(
                () => world.renames.rename(world.projectId, 'ruddlet'),
              );
              await until(
                () =>
                    world.foldersRunFor(one.chatId).last == renamed &&
                    world.chats.resumedAgentOf(one) != null,
              );
              final resumed = world.chats.resumedAgentOf(one)!;
              // Both in one report, as hc may tell them: the pause that either
              // lets go may end its terminal at once.
              world.chats.reportSession(
                resumed.id,
                sessionId: 's129-one',
                path: '${world.claudeFolderOf(renamed)}/s129-one.jsonl',
              );
              world.chats.terminals.status(resumed.id, 'idle');
              error = await renaming;
              oneRan = world.foldersRunFor(one.chatId);
              back = [
                (await world.projects.project(world.projectId)).folder,
                for (final chat in [one, two]) ...[
                  world.chats.stateOf(chat.chatId).pausedAt,
                  world.foldersRunFor(chat.chatId).last,
                  RenameWorld.valueAfter(
                    world.chats.runsOf(chat.chatId).last,
                    '--resume',
                  ),
                ],
              ];
            });

            test(
              'then it\'s refused as failed, naming chat two as not resumed in ruddlet.',
              () {
                expect(
                  (
                    error?.kind,
                    error?.message.startsWith(
                      'nothing moved: chat ${two.chatId} didn\'t resume in '
                      '${world.parent}/ruddlet: ',
                    ),
                  ),
                  (AgentErrorKind.failed, true),
                );
              },
            );

            test(
              'then chat one\'s agent ran in ruddlet, then paused again and came back in herdlet.',
              () {
                expect(oneRan.skip(1), [
                  '${world.parent}/ruddlet',
                  world.folder,
                ]);
              },
            );

            test(
              'then the project is at herdlet, and each agent comes back there on its session.',
              () {
                expect(back, [
                  world.folder,
                  null,
                  world.folder,
                  's129-one',
                  null,
                  world.folder,
                  's129-two',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given project herdlet with two Claude chats in it, idle, reporting sessions "s129-mid" and "s129-shut", '
      'hc refusing to run chat two\'s agent in ruddlet once chat one\'s turn there has started, and Claude ending its turn at an interrupt,',
      () {
        late RenameWorld world;
        late AgentView one;
        late AgentView two;
        late Completer<void> started;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          one = await world.claude(
            session: 's129-mid',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          two = await world.claude(
            session: 's129-shut',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          started = Completer<void>();
          addTearDown(() {
            if (!started.isCompleted) started.complete();
          });
          final answer = world.chats.core.onCall;
          world.chats.core.onCall = (method, params) {
            if (method == 'terminal.run' &&
                params['cwd'] == '${world.parent}/ruddlet' &&
                (params['labels'] as Map?)?['ruddr.chat'] == '${two.chatId}') {
              return started.future.then(
                (_) => throw FakeHcError(
                  'spawn_failed',
                  'no runs of chat two here',
                ),
              );
            }
            return answer(method, params);
          };
          addTearDown(() => world.chats.core.onCall = answer);
          world.chats.terminals.onInterrupt = (address) =>
              world.chats.terminals.status(address, 'idle');
        });

        group(
          'when you rename it to ruddlet, and chat one\'s agent, back in ruddlet, reports its session and starts a turn there,',
          () {
            late String renamed;
            late AgentException? error;
            late List<String> calls;
            late List<Object?> back;

            setUpAll(() async {
              renamed = '${world.parent}/ruddlet';
              final renaming = refusalOf(
                () => world.renames.rename(world.projectId, 'ruddlet'),
              );
              await until(
                () =>
                    world.foldersRunFor(one.chatId).last == renamed &&
                    world.chats.resumedAgentOf(one) != null,
              );
              final resumed = world.chats.resumedAgentOf(one)!;
              await world.chats.labelSession(
                resumed.id,
                sessionId: 's129-mid',
                path: '${world.claudeFolderOf(renamed)}/s129-mid.jsonl',
              );
              await world.chats.status(resumed.id, 'working');
              started.complete();
              error = await renaming;
              calls = [
                for (final method in world.chats.callsTo(resumed.id))
                  if (method == 'terminal.interrupt' ||
                      method == 'terminal.kill')
                    method,
              ];
              back = [
                (await world.projects.project(world.projectId)).folder,
                for (final chat in [one, two]) ...[
                  world.chats.stateOf(chat.chatId).pausedAt,
                  world.foldersRunFor(chat.chatId).last,
                  RenameWorld.valueAfter(
                    world.chats.runsOf(chat.chatId).last,
                    '--resume',
                  ),
                ],
              ];
            });

            test(
              'then it\'s refused as failed, naming chat two as not resumed in ruddlet.',
              () {
                expect(
                  (
                    error?.kind,
                    error?.message.startsWith(
                      'nothing moved: chat ${two.chatId} didn\'t resume in '
                      '$renamed: ',
                    ),
                  ),
                  (AgentErrorKind.failed, true),
                );
              },
            );

            test(
              'then chat one\'s turn in ruddlet is interrupted before its terminal ends, as Pause now does.',
              () {
                expect(calls, ['terminal.interrupt', 'terminal.kill']);
              },
            );

            test(
              'then the project is at herdlet, and each agent comes back there on its session.',
              () {
                expect(back, [
                  world.folder,
                  null,
                  world.folder,
                  's129-mid',
                  null,
                  world.folder,
                  's129-shut',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given project herdlet with two Claude chats in it, idle, reporting sessions "s129-late" and "s129-gone", '
      'and hc refusing to run chat two\'s agent in ruddlet, chat one\'s agent there slow to load its session, and Claude ending its turn at an interrupt,',
      () {
        late RenameWorld world;
        late AgentView one;
        late AgentView two;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          one = await world.claude(
            session: 's129-late',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          two = await world.claude(
            session: 's129-gone',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          final answer = world.chats.core.onCall;
          world.chats.core.onCall = (method, params) {
            if (method == 'terminal.run' &&
                params['cwd'] == '${world.parent}/ruddlet' &&
                (params['labels'] as Map?)?['ruddr.chat'] == '${two.chatId}') {
              throw FakeHcError('spawn_failed', 'no runs of chat two here');
            }
            return answer(method, params);
          };
          addTearDown(() => world.chats.core.onCall = answer);
          world.chats.terminals.onInterrupt = (address) =>
              world.chats.terminals.status(address, 'idle');
          world.chats.terminals.nextLoads = false;
        });

        group(
          'when you rename it to ruddlet, and chat one\'s agent, back in ruddlet, starts a turn there only after the interrupt that pauses it again, then reports its session,',
          () {
            late AgentException? error;
            late List<String> calls;

            setUpAll(() async {
              final renamed = '${world.parent}/ruddlet';
              final renaming = refusalOf(
                () => world.renames.rename(world.projectId, 'ruddlet'),
              );
              await until(
                () =>
                    world.foldersRunFor(one.chatId).last == renamed &&
                    world.chats.resumedAgentOf(one) != null,
              );
              final resumed = world.chats.resumedAgentOf(one)!;
              await until(
                () => world.chats
                    .callsTo(resumed.id)
                    .contains('terminal.interrupt'),
                what: 'the interrupt that pauses chat one again',
              );
              await until(
                () =>
                    world.chats.agentOf(one.chatId)?.status?.state ==
                    AgentState.idle,
                what: 'chat one idle after the interrupt',
              );
              await world.chats.status(resumed.id, 'working');
              // The pause it lets go ends its terminal at once.
              await world.chats.labelSession(
                resumed.id,
                sessionId: 's129-late',
                path: '${world.claudeFolderOf(renamed)}/s129-late.jsonl',
              );
              error = await renaming;
              calls = [
                for (final method in world.chats.callsTo(resumed.id))
                  if (method == 'terminal.interrupt' ||
                      method == 'terminal.kill')
                    method,
              ];
            });

            test(
              'then it\'s refused as failed, naming chat two as not resumed in ruddlet.',
              () {
                expect(
                  (
                    error?.kind,
                    error?.message.startsWith(
                      'nothing moved: chat ${two.chatId} didn\'t resume in '
                      '${world.parent}/ruddlet: ',
                    ),
                  ),
                  (AgentErrorKind.failed, true),
                );
              },
            );

            test(
              'then the turn it started after the first interrupt is interrupted too before its terminal ends.',
              () {
                expect(calls, [
                  'terminal.interrupt',
                  'terminal.interrupt',
                  'terminal.kill',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given project herdlet with two Claude chats in it, idle, reporting sessions "s129-asks" and "s129-left", '
      'and hc refusing to run chat two\'s agent in ruddlet once chat one is blocked there,',
      () {
        late RenameWorld world;
        late AgentView one;
        late AgentView two;
        late Completer<void> blocked;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          one = await world.claude(
            session: 's129-asks',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          two = await world.claude(
            session: 's129-left',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          blocked = Completer<void>();
          addTearDown(() {
            if (!blocked.isCompleted) blocked.complete();
          });
          final answer = world.chats.core.onCall;
          world.chats.core.onCall = (method, params) {
            if (method == 'terminal.run' &&
                params['cwd'] == '${world.parent}/ruddlet' &&
                (params['labels'] as Map?)?['ruddr.chat'] == '${two.chatId}') {
              return blocked.future.then(
                (_) => throw FakeHcError('spawn_failed', 'no runs here'),
              );
            }
            return answer(method, params);
          };
          addTearDown(() => world.chats.core.onCall = answer);
        });

        group(
          'when you rename it to ruddlet, and chat one\'s agent, back in ruddlet, reports its session and is blocked on its own dialog,',
          () {
            late String renamed;
            late AgentException? error;
            late List<Object?> after;

            setUpAll(() async {
              renamed = '${world.parent}/ruddlet';
              final renaming = refusalOf(
                () => world.renames.rename(world.projectId, 'ruddlet'),
              );
              await until(
                () =>
                    world.foldersRunFor(one.chatId).last == renamed &&
                    world.chats.resumedAgentOf(one) != null,
              );
              final resumed = world.chats.resumedAgentOf(one)!;
              await world.chats.labelSession(
                resumed.id,
                sessionId: 's129-asks',
                path: '${world.claudeFolderOf(renamed)}/s129-asks.jsonl',
              );
              world.chats.terminals.status(
                resumed.id,
                'blocked',
                kind: 'permission',
              );
              await until(
                () =>
                    world.chats.agentOf(one.chatId)?.status?.state ==
                    AgentState.blocked,
              );
              blocked.complete();
              error = await renaming;
              after = [
                (await world.projects.project(world.projectId)).folder,
                world.chats.stateOf(one.chatId).pausedAt,
                world.foldersRunFor(one.chatId).last,
                world.chats.stateOf(two.chatId).pausedAt != null,
                world.chats.chatOf(two.chatId).cwd,
              ];
            });

            test(
              'then it\'s refused as failed, chat two not resumed, and it stays renamed while chat one waits on your answer.',
              () {
                expect(
                  (
                    error?.kind,
                    error?.message.startsWith(
                      'chat ${two.chatId} didn\'t resume in $renamed: ',
                    ),
                    error?.message.endsWith(
                      ' · it stays renamed: answer it first · chat '
                      '${one.chatId} is blocked on its own dialog '
                      '(permission)',
                    ),
                  ),
                  (AgentErrorKind.failed, true, true),
                );
              },
            );

            test(
              'then the project is at ruddlet, chat one runs there, and chat two waits there paused.',
              () {
                expect(after, [renamed, null, renamed, true, renamed]);
              },
            );
          },
        );
      },
    );

    group(
      'Given project herdlet, and the team\'s settings naming how herdlet and garden land, among comments and other settings,',
      () {
        late RenameWorld world;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          await File(world.teamSettings).writeAsString(
            '# Our team.\n'
            'lanes:\n'
            '  standard: { review: reviewer }\n'
            'projects:\n'
            '  # The app\'s own.\n'
            '  herdlet: { branch: projects, push: [projects, main] }\n'
            '  garden:\n'
            '    branch: main\n',
          );
        });

        group('when you rename it to ruddlet,', () {
          late String after;

          setUpAll(() async {
            await world.renames.rename(world.projectId, 'ruddlet');
            after = await File(world.teamSettings).readAsString();
          });

          test(
            'then the team\'s settings name ruddlet\'s land in herdlet\'s place, the rest byte for byte.',
            () {
              expect(
                after,
                '# Our team.\n'
                'lanes:\n'
                '  standard: { review: reviewer }\n'
                'projects:\n'
                '  # The app\'s own.\n'
                '  ruddlet: { branch: projects, push: [projects, main] }\n'
                '  garden:\n'
                '    branch: main\n',
              );
            },
          );
        });
      },
    );

    group(
      'Given project herdlet with a Claude chat in it, idle, reporting session "s132-notes", '
      'and two notes of its on lines, Files\', one on herdlet\'s lib/sled.sled, the other on herdlet-sled\'s beside it,',
      () {
        late RenameWorld world;
        late ChatThread inside;
        late ChatThread beside;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          final claude = await world.claude(
            session: 's132-notes',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          inside = await world.threads.begin(
            claude.chatId,
            'Why slow?',
            place: () => (
              folder: world.folder,
              path: 'lib/sled.sled',
              first: 1,
              last: 1,
              lines: ['fn slow {'],
              marks: lineMarksOf(['fn slow {']),
              outdated: false,
            ),
          );
          beside = await world.threads.begin(
            claude.chatId,
            'And here?',
            place: () => (
              folder: '${world.parent}/herdlet-sled',
              path: 'lib/sled.sled',
              first: 1,
              last: 1,
              lines: ['fn slow {'],
              marks: lineMarksOf(['fn slow {']),
              outdated: false,
            ),
          );
          // Its record took what the notes sent it.
          await world.tookTyped(claude, session: 's132-notes');
        });

        group('when you rename it to ruddlet,', () {
          setUpAll(() async {
            await world.renames.rename(world.projectId, 'ruddlet');
          });

          test(
            'then the note in herdlet is on ruddlet\'s lib/sled.sled, and the one beside stays on herdlet-sled\'s.',
            () {
              expect(
                {
                  for (final thread in world.threads.threadsOf(
                    inside.chatId,
                  ))
                    thread.id: thread.folder,
                },
                {
                  inside.id: '${world.parent}/ruddlet',
                  beside.id: '${world.parent}/herdlet-sled',
                },
              );
            },
          );
        });
      },
    );

    group(
      'Given project herdlet with a Claude chat in it, idle, reporting session "s185-undo", '
      'and hc refusing to run anything in ruddlet, and each move of its folder the rename tells noted,',
      () {
        late RenameWorld world;
        final moves = <int>[];

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          await world.claude(
            session: 's185-undo',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          // Its resume there fails, after the project pointed at ruddlet.
          final answer = world.chats.core.onCall;
          world.chats.core.onCall = (method, params) {
            if (method == 'terminal.run' &&
                params['cwd'] == '${world.parent}/ruddlet') {
              throw FakeHcError('spawn_failed', 'no runs in ruddlet');
            }
            return answer(method, params);
          };
          addTearDown(() => world.chats.core.onCall = answer);
          world.renames.folderMoved = moves.add;
        });

        group('when you rename it to ruddlet, refused as nothing moved,', () {
          late AgentException? error;

          setUpAll(() async {
            error = await refusalOf(
              () => world.renames.rename(world.projectId, 'ruddlet'),
            );
          });

          test(
            'then its folder\'s move is told twice, to ruddlet and back, so the reads of either are read again (S185).',
            () {
              expect(
                [error?.kind, moves],
                [
                  AgentErrorKind.failed,
                  [world.projectId, world.projectId],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given project herdlet with a Claude chat in it, idle, reporting session "s132-undo", '
      'a note of its on herdlet\'s lib/sled.sled, Files\', and hc refusing to run anything in ruddlet,',
      () {
        late RenameWorld world;
        late ChatThread note;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          final claude = await world.claude(
            session: 's132-undo',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          note = await world.threads.begin(
            claude.chatId,
            'Why slow?',
            place: () => (
              folder: world.folder,
              path: 'lib/sled.sled',
              first: 1,
              last: 1,
              lines: ['fn slow {'],
              marks: lineMarksOf(['fn slow {']),
              outdated: false,
            ),
          );
          // Its record took what the note sent it.
          await world.tookTyped(claude, session: 's132-undo');
          // Its resume there fails, after the note moved with the project.
          final answer = world.chats.core.onCall;
          world.chats.core.onCall = (method, params) {
            if (method == 'terminal.run' &&
                params['cwd'] == '${world.parent}/ruddlet') {
              throw FakeHcError('spawn_failed', 'no runs in ruddlet');
            }
            return answer(method, params);
          };
          addTearDown(() => world.chats.core.onCall = answer);
        });

        group('when you rename it to ruddlet, refused as nothing moved,', () {
          late AgentException? error;

          setUpAll(() async {
            error = await refusalOf(
              () => world.renames.rename(world.projectId, 'ruddlet'),
            );
          });

          test('then the note is on herdlet\'s lib/sled.sled again.', () {
            expect(
              [
                error?.kind,
                world.threads
                    .threadsOf(note.chatId)
                    .singleWhere((thread) => thread.id == note.id)
                    .folder,
              ],
              [AgentErrorKind.failed, world.folder],
            );
          });
        });
      },
    );

    group(
      'Given project herdlet with a Claude chat in it, idle, reporting session "s132-both", '
      'two notes of its on herdlet\'s lib/sled.sled, Files\', and the database refusing to move the second,',
      () {
        late RenameWorld world;
        late ChatThread first;
        late ChatThread second;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'herdlet');
          final claude = await world.claude(
            session: 's132-both',
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          first = await world.threads.begin(
            claude.chatId,
            'Why slow?',
            place: () => (
              folder: world.folder,
              path: 'lib/sled.sled',
              first: 1,
              last: 1,
              lines: ['fn slow {'],
              marks: lineMarksOf(['fn slow {']),
              outdated: false,
            ),
          );
          second = await world.threads.begin(
            claude.chatId,
            'And here?',
            place: () => (
              folder: world.folder,
              path: 'lib/sled.sled',
              first: 2,
              last: 2,
              lines: ['  return 1'],
              marks: lineMarksOf(['  return 1']),
              outdated: false,
            ),
          );
          // Its record took what the notes sent it.
          await world.tookTyped(claude, session: 's132-both');
          await builder.build().db.unsafeExecute('''
            CREATE TRIGGER s132_refuse_second_move
            BEFORE UPDATE OF "folder" ON "chat_thread"
            WHEN NEW.id = ${second.id} AND NEW.folder != OLD.folder
            BEGIN
              SELECT RAISE(ABORT, 'the second note stays');
            END;
          ''');
          addTearDown(
            () => builder.build().db.unsafeExecute(
              'DROP TRIGGER IF EXISTS s132_refuse_second_move',
            ),
          );
        });

        group('when you rename it to ruddlet,', () {
          late AgentException? error;
          late List<String?> held;
          late List<String?> stored;

          setUpAll(() async {
            error = await refusalOf(
              () => world.renames.rename(world.projectId, 'ruddlet'),
            );
            held = [
              for (final thread in world.threads.threadsOf(first.chatId))
                thread.folder,
            ];
            stored = [
              for (final thread in await ChatThread.db.find(
                builder.build(),
                where: (t) => t.id.inSet(<int>{first.id!, second.id!}),
                orderBy: (t) => t.id,
              ))
                thread.folder,
            ];
          });

          test('then it\'s refused as failed, nothing moved.', () {
            expect(
              (error?.kind, error?.message.startsWith('nothing moved: ')),
              (AgentErrorKind.failed, true),
            );
          });

          test(
            'then both notes are on herdlet\'s lib/sled.sled again, as the server holds them.',
            () {
              expect(held, [world.folder, world.folder]);
            },
          );

          test('then both are on herdlet\'s in the database too.', () {
            expect(stored, [world.folder, world.folder]);
          });
        });
      },
    );

    group(
      'Given project notes, Grok\'s session "Count the files" that ran in it outside Ruddr, '
      'and notes renamed to ledger since, its old path a link to it,',
      () {
        const session = 'c0ffee00-0000-4000-8000-00000000038b';
        late RenameWorld world;
        late ProjectView ledger;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'notes');
          await grokRecord(
            world.grokHome,
            session,
            folders: [world.folder],
            title: 'Count the files',
          );
          ledger = await world.renames.rename(world.projectId, 'ledger');
        });

        group('when Bring in lists it and you bring it in,', () {
          late FoundRepository listed;
          late String? runsIn;

          setUpAll(() async {
            final agents = world.chats.agents;
            listed = (await FoundAgents(
              agents: agents,
              outside: agents.outside!,
              projects: world.projects,
            ).look()).singleWhere((each) => each.projectId == world.projectId);
            final found = listed.agents.single;
            final brought = await agents.beginBringIn(
              LaunchRequest(
                kind: found.kind,
                cwd: found.folder,
                session: found.session,
              ),
            );
            await until(
              () => agents.agentOf(brought.chatId)?.live ?? false,
              what: 'its Grok terminal',
            );
            runsIn = agents.chat(brought.chatId)?.cwd;
          });

          test('then it is listed under ledger, in ledger\'s folder.', () {
            expect(
              [listed.folder, listed.agents.single.folder],
              [ledger.folder, ledger.folder],
            );
          });

          test('then its chat runs in ledger.', () {
            expect(runsIn, ledger.folder);
          });
        });
      },
    );

    group(
      'Given project notes, renamed to ledger since, '
      'and Grok\'s session "Count the files" that ran in notes outside Ruddr before, brought in from Bring in under ledger, its agent ended since,',
      () {
        const session = 'c0ffee00-0000-4000-8000-00000000038c';
        late RenameWorld world;
        late int chatId;

        setUpAll(() async {
          world = await RenameWorld.start(builder, name: 'notes');
          await grokRecord(
            world.grokHome,
            session,
            folders: [world.folder],
            title: 'Count the files',
          );
          await world.renames.rename(world.projectId, 'ledger');
          final agents = world.chats.agents;
          final found = (await FoundAgents(
            agents: agents,
            outside: agents.outside!,
            projects: world.projects,
          ).look()).singleWhere((each) => each.projectId == world.projectId);
          final brought = await agents.beginBringIn(
            LaunchRequest(
              kind: AgentKind.grok,
              cwd: found.agents.single.folder,
              session: session,
            ),
          );
          chatId = brought.chatId;
          await until(
            () => agents.agentOf(chatId)?.live ?? false,
            what: 'its Grok terminal',
          );
          world.chats.terminals.exit(agents.agentOf(chatId)!.id, exitCode: 0);
          await until(
            () => agents.agentOf(chatId)?.live != true,
            what: 'its Grok terminal to end',
          );
        });

        test(
          'when you rename the project to journal, '
          'then its chat runs in journal, as its project does.',
          () async {
            final journal = await world.renames.rename(
              world.projectId,
              'journal',
            );

            expect(world.chats.agents.chat(chatId)?.cwd, journal.folder);
          },
        );
      },
    );

    test(
      'Given project herdlet with a Claude chat in it, idle, and the page on "plan" that chat opened of its plan.md, '
      'when you rename it to ruddlet, another folder with its own plan.md takes herdlet\'s place, and the chat publishes the page, '
      'then its v2 holds ruddlet\'s file (S845).',
      () async {
        final world = await RenameWorld.start(
          builder,
          name: 'herdlet',
          decisions: true,
        );
        final claude = await world.claude(
          session: 's845-plan',
          model: 'claude-haiku-5-5',
          effort: 'low',
        );
        final plan = File('${world.folder}/plan.md');
        await plan.writeAsString('# Ruddlet\'s\n');
        final decisions = world.chats.decisions!;
        await decisions.pages.open(
          tokenOf(world.chats.core, claude.chatId),
          file: plan.path,
          topic: 'plan',
        );

        await world.renames.rename(world.projectId, 'ruddlet');
        await Link(world.folder).delete();
        await Directory(world.folder).create();
        await File('${world.folder}/plan.md').writeAsString('# Another\n');
        await decisions.pages.publish(
          tokenOf(world.chats.core, claude.chatId),
          topic: 'plan',
        );

        expect(
          await File(
            '${decisions.directory}/pages/${world.projectId}/plan/v2/files/plan.md',
          ).readAsString(),
          '# Ruddlet\'s\n',
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
