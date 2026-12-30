import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../state/support/state_world.dart';
import '../team/support/team_support.dart';
import '../threads/support/thread_world.dart';
import 'support/decision_world.dart';

/// A line of a thread that can't be read, as a disk's fault leaves one
/// (S903): on a decision, a page, a chat's thread and a block of its state
/// alike, the others read, what's added goes after it, it stays in the file
/// as it is, and the log says which file has it.
void main() {
  /// Cuts line [line], from 1, of the file at [path] to its first
  /// [characters], and returns what's left of it.
  Future<String> cutLine(
    String path, {
    required int line,
    required int characters,
  }) async {
    final lines = await File(path).readAsLines();
    lines[line - 1] = lines[line - 1].substring(0, characters);
    await File(path).writeAsString('${lines.join('\n')}\n');
    return lines[line - 1];
  }

  withServerpod(
    'A thread\'s line that can\'t be read',
    (builder, _) {
      group(
        'Given editor/p1 with your notes "One", "Two" and "Three", and the line of "Two" cut short in its file while the server was down,',
        () {
          late DecisionWorld world;
          late Teammate caller;
          late int id;
          late String path;
          late String left;

          Future<void> note(String text) => world.decisions.note(
            id,
            version: 1,
            pin: 'q',
            text: text,
          );

          setUpAll(() async {
            world = await DecisionWorld.start(builder);
            caller = await world.coordinatorOf('app');
            await world.decisions.open(
              caller.token,
              topic: 'editor',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which preview opens?\n## A. The latest version',
            );
            id = (await world.rowsOf(caller)).single.id!;
            await note('One');
            await note('Two');
            await note('Three');
            path = '${world.folderOf(caller, 'editor', 'p1')}/thread.jsonl';
            await world.stopDecisions();
            left = await cutLine(path, line: 2, characters: 40);
          });

          group('when the server starts again and you note "Four",', () {
            late List<String?> read;
            late List<String> kept;

            setUpAll(() async {
              await world.restart();
              await note('Four');
              read = [
                for (final entry in (await world.viewing(id)).first.thread!)
                  entry.text,
              ];
              kept = await File(path).readAsLines();
            });

            test('then its thread reads "One", "Three" and "Four".', () {
              expect(read, ['One', 'Three', 'Four']);
            });

            test(
              'then the line cut short is still second in the file, with "Four" the fourth.',
              () {
                expect(
                  [kept.length, kept[1], kept[3]],
                  [4, left, contains('"Four"')],
                );
              },
            );

            test(
              'then the log says that 1 line of that file can\'t be read, once.',
              () {
                expect(world.logLines.where((line) => line.contains(path)), [
                  "1 line of $path can't be read: it's passed over, and stays "
                      'there',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given editor/p1 whose agent got your note "One", the last in its thread, its line cut short with no line break after it while the server was down,',
        () {
          late DecisionWorld world;
          late Teammate caller;
          late int id;
          late String path;

          setUpAll(() async {
            world = await DecisionWorld.start(builder, typesNotes: true);
            caller = await world.coordinatorOf('app');
            await world.decisions.open(
              caller.token,
              topic: 'editor',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which preview opens?\n## A. The latest version',
            );
            id = (await world.rowsOf(caller)).single.id!;
            await world.decisions.note(id, version: 1, pin: 'q', text: 'One');
            await until(
              () => world
                  .typedInto(caller.agent.id)
                  .any((text) => text.contains('One')),
              what: 'its agent given "One"',
            );
            path = '${world.folderOf(caller, 'editor', 'p1')}/thread.jsonl';
            await world.stopDecisions();
            final whole = await File(path).readAsString();
            await File(path).writeAsString(whole.substring(0, 40));
          });

          group('when the server starts again and you note "Two",', () {
            late List<String?> read;

            setUpAll(() async {
              await world.restart();
              await world.decisions.note(id, version: 1, pin: 'q', text: 'Two');
              await until(
                () => world
                    .typedInto(caller.agent.id)
                    .any((text) => text.contains('Two')),
                what: 'its agent given "Two"',
              );
              read = [
                for (final entry in (await world.viewing(id)).first.thread!)
                  entry.id,
              ];
            });

            test(
              'then "Two", which its agent got, is n2, past the note whose line was cut.',
              () {
                expect(read, ['n2']);
              },
            );
          });
        },
      );

      group(
        'Given a page on "design" with your notes "One", "Two" and "Three", and the line of "Two" no longer text in its file while the server was down,',
        () {
          late DecisionWorld world;
          late Teammate caller;
          late int id;
          late File file;
          late List<int> broken;

          Future<void> note(String text) => world.pages.note(
            id,
            version: 1,
            path: '#rules',
            element: 'Rules',
            text: text,
          );

          setUpAll(() async {
            world = await DecisionWorld.start(builder);
            final repository = await gitRepository(name: 'app');
            caller = await world.coordinatorInRepository(repository);
            await writeIn(
              repository,
              'design/index.html',
              '<section id="rules"><p>Drawn</p></section>',
            );
            await world.pages.open(
              caller.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            id = (await world.pageRowsOf(caller)).single.id!;
            await note('One');
            await note('Two');
            await note('Three');
            file = File('${world.pageFolderOf(caller, 'design')}/thread.jsonl');
            await world.stopDecisions();
            final lines = await file.readAsLines();
            final before = '${lines.first}\n'.codeUnits;
            broken = [0xff, 0xfe, 0x00, 0xc3];
            await file.writeAsBytes([
              ...before,
              ...broken,
              ...'\n${lines.last}\n'.codeUnits,
            ]);
          });

          group('when the server starts again and you note "Four",', () {
            late List<String?> read;
            late List<int> kept;

            setUpAll(() async {
              await world.restart();
              await note('Four');
              final page = await untilDone(
                world.pages.get(id).first,
                'the page as the app gets it',
              );
              read = [
                for (final entry in page.thread!)
                  if (entry.kind == PageEntryKind.note) entry.text,
              ];
              kept = await file.readAsBytes();
            });

            test('then its thread reads "One", "Three" and "Four".', () {
              expect(read, ['One', 'Three', 'Four']);
            });

            test(
              'then the bytes of the broken line are still in the file.',
              () {
                expect(
                  kept.skip(kept.indexOf(0x0a) + 1).take(broken.length + 1),
                  [...broken, 0x0a],
                );
              },
            );

            test(
              'then the log says that 1 line of that file can\'t be read, once.',
              () {
                expect(
                  world.logLines.where((line) => line.contains(file.path)),
                  [
                    "1 line of ${file.path} can't be read: it's passed over, "
                        'and stays there',
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a chat\'s thread "Release notes" with its agent\'s messages "One", "Two" and "Three", and the line of "Two" cut short in its file,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          late String path;
          late String left;

          setUpAll(() async {
            world = await ThreadWorld.start(builder);
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            await world.threads.reply(chat.token, 't1', 'One');
            await world.threads.reply(chat.token, 't1', 'Two');
            await world.threads.reply(chat.token, 't1', 'Three');
            path = '${world.directory.path}/threads/${chat.chatId}/t1.jsonl';
            left = await cutLine(path, line: 2, characters: 40);
          });

          group('when its agent writes "Four" and you read it twice,', () {
            late List<String?> read;
            late List<String> kept;

            setUpAll(() async {
              await world.threads.reply(chat.token, 't1', 'Four');
              await world.threadItems(thread.id!);
              read = [
                for (final item in await world.threadItems(thread.id!))
                  if (item.kind == ChatItemKind.assistantText) item.text,
              ];
              kept = await File(path).readAsLines();
            });

            test('then it reads "One", "Three" and "Four".', () {
              expect(read, ['One', 'Three', 'Four']);
            });

            test(
              'then the line cut short is still second in the file, with "Four" the fourth.',
              () {
                expect(
                  [kept.length, kept[1], kept[3]],
                  [4, left, contains('"Four"')],
                );
              },
            );

            test(
              'then the log says that 1 line of that file can\'t be read, once.',
              () {
                expect(world.logLines.where((line) => line.contains(path)), [
                  "1 line of $path can't be read: it's passed over, and stays "
                      'there',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given the item s24 in a chat\'s state with your questions "One?", "Two?" and "Three?", and the line of "Two?" cut short in its file while the server was down,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late String path;
          late String left;

          setUpAll(() async {
            world = await StateWorld.start(
              builder,
              clock: DateTime(2026, 11, 9, 17, 2),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: 'Review round 3',
            );
            await world.state.ask(coordinator.chatId, 's24', 'One?');
            await world.state.ask(coordinator.chatId, 's24', 'Two?');
            await world.state.ask(coordinator.chatId, 's24', 'Three?');
            path = '${world.folderOf(coordinator, 's24')}/thread.jsonl';
            await world.restart(
              whileDown: () async {
                left = await cutLine(path, line: 2, characters: 40);
              },
            );
          });

          group('when you ask "Four?",', () {
            late List<String?> read;
            late List<String> kept;

            setUpAll(() async {
              await world.state.ask(coordinator.chatId, 's24', 'Four?');
              read = [
                for (final entry in (await world.state.blockOf(
                  coordinator.chatId,
                  's24',
                ))!.thread)
                  entry.text,
              ];
              kept = await File(path).readAsLines();
            });

            test('then its thread reads "One?", "Three?" and "Four?".', () {
              expect(read, ['One?', 'Three?', 'Four?']);
            });

            test(
              'then the line cut short is still second in the file, with "Four?" the fourth.',
              () {
                expect(
                  [kept.length, kept[1], kept[3]],
                  [4, left, contains('"Four?"')],
                );
              },
            );

            test(
              'then the log says that 1 line of that file can\'t be read, once.',
              () {
                expect(world.logLines.where((line) => line.contains(path)), [
                  "1 line of $path can't be read: it's passed over, and stays "
                      'there',
                ]);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
