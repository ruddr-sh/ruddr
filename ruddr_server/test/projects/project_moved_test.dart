import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/projects/folder_moves.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/github_projects.dart' show gitHubAs;
import 'support/rename_world.dart';

/// A project whose folder you moved yourself (S837; small-r10/p2 A;
/// agents.md, A project whose folder is gone): it says so, and where its
/// repository stands now; pointed there, its chats go on in the new folder,
/// and a link to it stays at the old one. Ruddr never moves it by itself, and
/// points it at another folder once you said yes to what that holds.
void main() {
  withServerpod(
    'A project whose folder you moved',
    (builder, _) {
      /// What [asked] was refused with, in words; null when it wasn't.
      Future<String?> refusalOf(Future<Object?> asked) => asked.then<String?>(
        (_) => null,
        onError: (Object error) => (error as AgentException).message,
      );

      /// Commits [message] in the repository at [folder].
      Future<void> commitIn(String folder, String message) => RenameWorld.git(
        folder,
        ['commit', '-q', '--allow-empty', '-m', message],
      );

      /// Makes a repository at [folder] with one commit, [message], and no
      /// remote.
      Future<void> repositoryAt(String folder, String message) async {
        await Directory(folder).create();
        await RenameWorld.git(folder, ['init', '-q']);
        await commitIn(folder, message);
      }

      /// Points [world]'s project at [folder] as the app does: with your yes to
      /// what it said the folder holds.
      Future<void> pointWithYes(RenameWorld world, String folder) async {
        final fit = await world.renames.places!.fits(world.projectId, folder);
        await world.renames.pointAt(world.projectId, folder, yes: fit.holds);
      }

      group(
        'Given project atlas with a Claude chat in it, idle, reporting session "s837-moved",',
        () {
          late RenameWorld world;
          late AgentView claude;
          late String moved;

          setUp(() async {
            world = await RenameWorld.start(builder, name: 'atlas');
            claude = await world.claude(
              session: 's837-moved',
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            moved = '${world.parent}/dart/atlas';
          });

          /// Lets the server look at the folders, and its devices hear all it
          /// tells of them.
          Future<void> look() async {
            await world.projects.lookAtFolders();
            await pumpEventQueue();
          }

          /// Another start of the server's projects, over what's kept, until
          /// the test ends.
          Future<ProjectService> startedAgain() async {
            final projects = ProjectService(
              withSession: <T>(action) => action(builder.build()),
              environment: scratchGit,
            );
            await projects.start();
            addTearDown(projects.close);
            return projects;
          }

          /// Moves atlas's folder to [to] by hand, and lets the server look.
          Future<void> moveByHand(String to) async {
            await Directory(to).parent.create(recursive: true);
            await Directory(world.folder).rename(to);
            await look();
          }

          test('when its folder goes where New project doesn\'t look, '
              'then it\'s told as gone, with no place found.', () async {
            await moveByHand(moved);

            final gone = world.told.gone;
            expect([gone != null, gone?.foundAt], [true, null]);
          });

          test('when its folder goes where New project looks, '
              'then it\'s told as gone, its repository found there.', () async {
            final beside = '${world.parent}/atlas-moved';
            await moveByHand(beside);

            final gone = world.told.gone;
            expect((gone?.foundAt, gone?.leavesLink), (beside, true));
          });

          test('when another repository alone stands where New project looks, '
              'then it\'s told as gone, with no place found.', () async {
            final other = '${world.parent}/tide';
            await Directory(other).create();
            await RenameWorld.git(other, ['init', '-q']);
            await RenameWorld.git(other, [
              'commit',
              '-q',
              '--allow-empty',
              '-m',
              'Tide',
            ]);
            await moveByHand(moved);

            expect(world.told.gone?.foundAt, isNull);
          });

          test('when its folder goes and you name one that isn\'t there, '
              'then it says that there\'s none, in a sentence.', () async {
            await moveByHand(moved);

            final fit = await world.renames.places!.fits(
              world.projectId,
              '${world.parent}/nowhere',
            );

            expect(
              (fit.there, fit.refusal),
              (false, 'There\'s no folder at ${world.parent}/nowhere.'),
            );
          });

          test('when its folder goes and you name where it is, '
              'then it fits, as the same repository.', () async {
            await moveByHand(moved);

            final fit = await world.renames.places!.fits(
              world.projectId,
              moved,
            );

            expect((fit.there, fit.same, fit.refusal), (true, true, null));
          });

          test('when its folder goes and is put back, '
              'then it\'s told as standing.', () async {
            await moveByHand(moved);
            await Directory(moved).rename(world.folder);
            await look();

            expect(world.told.gone, isNull);
          });

          group('and you moved it to dart/atlas,', () {
            setUp(() => moveByHand(moved));

            test(
              'when you point it there, '
              'then it stands there, by its name, told as standing.',
              () async {
                await world.renames.pointAt(world.projectId, moved);

                final told = world.told;
                expect(
                  (told.folder, told.name, told.gone),
                  (moved, 'atlas', null),
                );
              },
            );

            test('when you point it there, '
                'then no device is told that it renames.', () async {
              await world.renames.pointAt(world.projectId, moved);

              expect(
                world.events.where((event) => event.project?.renaming != null),
                isEmpty,
              );
            });

            test('when you point it there, '
                'then its agent runs again in the new folder.', () async {
              await world.renames.pointAt(world.projectId, moved);

              expect(world.foldersRunFor(claude.chatId).last, moved);
            });

            test(
              'when you point it there, '
              'then Claude finds its session in its folder for the new path.',
              () async {
                await world.renames.pointAt(world.projectId, moved);

                expect(
                  await File(
                    '${world.claudeFolderOf(moved)}/s837-moved.jsonl',
                  ).exists(),
                  isTrue,
                );
              },
            );

            test(
              'when you point it there, a session you ran there since in Claude\'s folder for it, '
              'then both sessions stand in it.',
              () async {
                final since = File(
                  '${world.claudeFolderOf(moved)}/since.jsonl',
                );
                await since.parent.create(recursive: true);
                await since.writeAsString('{}\n');

                await world.renames.pointAt(world.projectId, moved);

                expect(
                  [
                    for (final each in ['s837-moved', 'since'])
                      await File(
                        '${world.claudeFolderOf(moved)}/$each.jsonl',
                      ).exists(),
                  ],
                  [true, true],
                );
              },
            );

            test('when you point it there, '
                'then a link to it stays at the old place.', () async {
              await world.renames.pointAt(world.projectId, moved);

              expect(await Link(world.folder).target(), moved);
            });

            test(
              'when something new stands at the old place and you point it there, '
              'then what stands at the old place stays.',
              () async {
                await File('${world.folder}/notes.md').create(recursive: true);

                await world.renames.pointAt(world.projectId, moved);

                expect(
                  await FileSystemEntity.type(world.folder, followLinks: false),
                  FileSystemEntityType.directory,
                );
              },
            );

            test(
              'when another repository is made at the old place and you point it there, '
              'then it stands there, and the other repository stays as it is.',
              () async {
                await Directory(world.folder).create();
                await RenameWorld.git(world.folder, ['init', '-q']);
                await RenameWorld.git(world.folder, [
                  'commit',
                  '-q',
                  '--allow-empty',
                  '-m',
                  'Another',
                ]);

                await world.renames.pointAt(world.projectId, moved);

                expect(
                  (
                    world.told.folder,
                    await RenameWorld.git(world.folder, [
                      'log',
                      '--format=%s',
                    ]),
                  ),
                  (moved, 'Another'),
                );
              },
            );

            test('when you point it at a folder that isn\'t there, '
                'then it\'s refused, naming the folder.', () async {
              final nowhere = '${world.parent}/nowhere';

              expect(
                await refusalOf(
                  world.renames.pointAt(world.projectId, nowhere),
                ),
                'no folder at $nowhere',
              );
            });

            test('when you point it at another repository with no yes, '
                'then it\'s refused, saying what that is.', () async {
              final other = '${world.parent}/tide';
              await repositoryAt(other, 'Tide');

              expect(
                await refusalOf(world.renames.pointAt(world.projectId, other)),
                '$other is another repository, with nothing on GitHub.',
              );
            });

            test(
              'when you point it at another repository with your yes, '
              'then it stands there, and still does after a look and a start.',
              () async {
                final other = '${world.parent}/tide';
                await repositoryAt(other, 'Tide');

                await pointWithYes(world, other);
                await look();
                final again = await startedAgain();
                await again.lookAtFolders();

                final after = await again.view(world.projectId);
                expect(
                  (
                    world.told.folder,
                    world.told.gone,
                    after.folder,
                    after.gone,
                  ),
                  (other, null, other, null),
                );
              },
            );

            test(
              'when you point it at a folder in no repository with your yes, '
              'then it stands there, in no repository.',
              () async {
                final plain = '${world.parent}/plain';
                await Directory(plain).create();

                await pointWithYes(world, plain);
                await look();

                final told = world.told;
                expect(
                  (told.folder, told.gone, told.repository),
                  (plain, null, false),
                );
              },
            );

            test(
              'when you point it at a repository with no commit with your yes, which then has its first, and the server starts again, '
              'then it stands there.',
              () async {
                final begun = '${world.parent}/begun';
                await Directory(begun).create();
                await RenameWorld.git(begun, ['init', '-q']);

                await pointWithYes(world, begun);
                await commitIn(begun, 'Begun');
                final again = await startedAgain();
                await again.lookAtFolders();

                expect((await again.view(world.projectId)).gone, isNull);
              },
            );

            test(
              'when you said yes to a repository with no commit, and another is made in its place, '
              'then it\'s gone.',
              () async {
                final begun = '${world.parent}/begun';
                await Directory(begun).create();
                await RenameWorld.git(begun, ['init', '-q']);
                await pointWithYes(world, begun);
                await look();

                await Directory(begun).rename('${world.parent}/begun-moved');
                await repositoryAt(begun, 'Tide');
                await look();

                expect(world.told.gone, isNotNull);
              },
            );

            test(
              'when you said yes to a repository with no commit, and another with none is made in its place, '
              'then it\'s gone.',
              () async {
                final begun = '${world.parent}/begun';
                await Directory(begun).create();
                await RenameWorld.git(begun, ['init', '-q']);
                await pointWithYes(world, begun);
                await look();

                await Directory(begun).rename('${world.parent}/begun-moved');
                await Directory(begun).create();
                await RenameWorld.git(begun, ['init', '-q']);
                await look();

                expect(world.told.gone, isNotNull);
              },
            );

            test(
              'when you said yes to another repository, and yet another is made in its place, '
              'then it\'s gone.',
              () async {
                final other = '${world.parent}/tide';
                await repositoryAt(other, 'Tide');
                await pointWithYes(world, other);
                await look();

                await Directory(other).rename('${world.parent}/tide-moved');
                await repositoryAt(other, 'Harbor');
                await look();

                expect(world.told.gone, isNotNull);
              },
            );

            test(
              'when you said yes to another repository, and it\'s moved beside, '
              'then no place is found: the yes was for that folder.',
              () async {
                final other = '${world.parent}/tide';
                await repositoryAt(other, 'Tide');
                await pointWithYes(world, other);
                await look();

                await Directory(other).rename('${world.parent}/tide-moved');
                await look();

                final gone = world.told.gone;
                expect([gone != null, gone?.foundAt], [true, null]);
              },
            );

            test(
              'when you said yes to another repository and then name where its own is, '
              'then it fits, as the same repository.',
              () async {
                final other = '${world.parent}/tide';
                await repositoryAt(other, 'Tide');
                await pointWithYes(world, other);

                final fit = await world.renames.places!.fits(
                  world.projectId,
                  moved,
                );

                expect((fit.there, fit.same, fit.refusal), (true, true, null));
              },
            );

            test(
              'when another repository is made at the old place and you say yes to it, '
              'then it stands there, its agent as it was.',
              () async {
                await repositoryAt(world.folder, 'Another');
                final runs = world.foldersRunFor(claude.chatId).length;

                await pointWithYes(world, world.folder);
                await look();

                expect(
                  (
                    world.told.folder,
                    world.told.gone,
                    world.foldersRunFor(claude.chatId).length - runs,
                  ),
                  (world.folder, null, 0),
                );
              },
            );

            test(
              'when you point it at another repository with your yes, and yet another takes that one\'s place while a land ends, '
              'then it\'s refused, saying what stands there, and nothing moves.',
              () async {
                final other = '${world.parent}/tide';
                await repositoryAt(other, 'Tide');
                final land = Completer<void>();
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

                final refused = refusalOf(pointWithYes(world, other));
                await until(
                  () => world.projects.isRenaming(world.projectId),
                  what: 'the project pointed, its folder waiting for the land',
                );
                await Directory(other).rename('${world.parent}/tide-moved');
                await Directory(other).create();
                land.complete();

                expect(
                  (
                    await refused,
                    (await world.projects.project(world.projectId)).folder,
                  ),
                  ('$other holds no repository.', world.folder),
                );
              },
            );

            test(
              'when you point it at another repository with your yes, and yet another takes that one\'s place as its agents\' files move, '
              'then it\'s refused, saying what stands there, and nothing moves.',
              () async {
                final other = '${world.parent}/tide';
                await repositoryAt(other, 'Tide');
                world.renames.keeps.agents.add(
                  _CarriedAs(() async {
                    await Directory(other).rename('${world.parent}/tide-moved');
                    await Directory(other).create();
                  }),
                );

                final refused = await refusalOf(pointWithYes(world, other));

                expect(
                  (
                    refused,
                    (await world.projects.project(world.projectId)).folder,
                  ),
                  (
                    'nothing moved: $other holds no repository.',
                    world.folder,
                  ),
                );
              },
            );

            test('when you point it at another project\'s folder, '
                'then it\'s refused, naming that project.', () async {
              final other = '${world.parent}/harbor';
              await world.projects.make(
                other,
                name: 'Harbor',
                makeFolder: true,
              );
              await RenameWorld.git(other, ['init', '-q']);

              expect(
                await refusalOf(world.renames.pointAt(world.projectId, other)),
                '$other is Harbor\'s folder',
              );
            });
          });

          test('when you point it elsewhere, its folder where it was, '
              'then it\'s refused, saying where it stands.', () async {
            expect(
              await refusalOf(world.renames.pointAt(world.projectId, moved)),
              'atlas is still at ${world.folder}',
            );
          });
        },
      );

      group(
        'Given project atlas, whose origin me/atlas is your fork of its upstream acme/atlas, its folder gone, and an ordinary clone of me/atlas, its origin alone, at atlas-again,',
        () {
          late RenameWorld world;
          late String clone;

          setUp(() async {
            final (:github, :client) = await gitHubAs('me');
            github
              ..putRepository('me/atlas', parent: 'acme/atlas')
              ..putRepository('acme/atlas');
            world = await RenameWorld.start(
              builder,
              name: 'atlas',
              gitHub: client,
              remotes: {'origin': 'me/atlas', 'upstream': 'acme/atlas'},
            );
            // Read once, its row has the source and your fork.
            await world.projects.gitHubOf(world.projectId);
            await world.projects.lookAtFolders();
            clone = '${world.parent}/atlas-again';
            await RenameWorld.git(world.parent, [
              'clone',
              '-q',
              world.folder,
              clone,
            ]);
            await RenameWorld.git(clone, [
              'remote',
              'set-url',
              'origin',
              'https://github.com/me/atlas.git',
            ]);
            await Directory(world.folder).delete(recursive: true);
            await world.projects.lookAtFolders();
          });

          test('when the server looks for it, '
              'then it\'s found at the clone.', () async {
            final gone = (await world.projects.view(world.projectId)).gone;

            expect(gone?.foundAt, clone);
          });

          test(
            'when you point it there, GitHub is read of it, and the server looks again, '
            'then it stands there, with nothing asked.',
            () async {
              await world.renames.pointAt(world.projectId, clone);
              await world.projects.gitHubOf(world.projectId);
              await world.projects.lookAtFolders();

              final now = await world.projects.view(world.projectId);
              expect((now.folder, now.gone), (clone, null));
            },
          );
        },
      );

      test(
        r'Given a server in WSL, which reaches C:\Users\you\atlas where you moved project atlas, '
        r'when you point atlas at C:\Users\you\atlas, '
        'then it stands there.',
        () async {
          late final String moved;
          final world = await RenameWorld.start(
            builder,
            name: 'atlas',
            fromWindows: (windows) async =>
                windows == r'C:\Users\you\atlas' ? moved : null,
          );
          moved = '${world.parent}/dart/atlas';
          await Directory(moved).parent.create();
          await Directory(world.folder).rename(moved);
          await world.projects.lookAtFolders();

          await world.renames.pointAt(
            world.projectId,
            r'C:\Users\you\atlas',
          );

          expect(world.told.folder, moved);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// An agent's files, none of which move, whose turn to be carried has [carried]
/// run (mechanics only).
final class _CarriedAs extends FolderKeeps {
  _CarriedAs(this.carried);

  final Future<void> Function() carried;

  @override
  AgentKind get kind => AgentKind.claude;

  @override
  Future<List<FolderMove>> movesFor(
    String from,
    String to,
    Iterable<String> folders, {
    bool joins = false,
  }) async => const [];

  @override
  Future<void> carry(String from, String to, Undos undos) => carried();

  @override
  Future<void> trust(String folder, {required String savedAt}) async {}

  @override
  Future<SessionsOnDisk> onDisk() => throw UnimplementedError();
}
