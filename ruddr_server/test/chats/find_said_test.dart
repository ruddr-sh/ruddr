import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/chats/pauses.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show askNote;
import 'package:ruddr_server/src/transcripts/kept_look.dart' show KeptLook;
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart' show asAgent, asOwner;
import '../threads/support/thread_world.dart';
import '../transcripts/image_paths_test.dart' show png;
import '../transcripts/support/fixtures.dart' show scratchFolder, writeLines;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show
        claudeImagePrompt,
        claudeImageSources,
        claudePrompt,
        claudeReply,
        claudeTurnEnd;
import 'support/link_lines.dart' show claudeOutput, claudeToolUse;
import 'support/said_world.dart';

// A Find through every chat (S836; design page 133, *Find*): each chat where
// the words were said, once, the latest first, with its newest line that says
// them and how many do.

DateTime at(int minute) => DateTime.utc(2026, 12, 23, 15, minute);

void main() {
  withServerpod('A Find through every chat', (builder, endpoints) {
    late ThreadWorld chats;
    late SaidWorld world;

    setUp(() async {
      chats = await ThreadWorld.start(builder, now: () => at(0));
      world = await SaidWorld.over(chats.chats, threads: chats.threads);
    });

    group(
      'Given a chat that said "The tide is in." at 15:01 and "The tide turned." at 15:03, one that said "No boats today." at 15:04, and one that said "A tide table." at 15:05, all kept,',
      () {
        late ThreadChat harbor;
        late ThreadChat atlas;
        late ThreadChat tide;

        setUp(() async {
          harbor = await chatSaying(chats, 'harbor', [
            ('h1', 'The tide is in.', at(1)),
            ('h2', 'The tide turned.', at(3)),
          ]);
          atlas = await chatSaying(chats, 'atlas', [
            ('a1', 'No boats today.', at(4)),
          ]);
          tide = await chatSaying(chats, 'tide', [
            ('t1', 'A tide table.', at(5)),
          ]);
          await world.keepsAll();
        });

        test(
          'when "tide" is looked for, '
          'then the two that said it are found, once each, the latest first, with the newest line that says it and how many do.',
          () async {
            final found = await world.found('tide');

            expect(
              [
                for (final chat in found)
                  (
                    chat.chatId,
                    chat.newest.itemId,
                    chat.newest.text,
                    chat.count,
                  ),
              ],
              [
                (tide.chatId, 't1', 'A tide table.', 1),
                (harbor.chatId, 'h2', 'The tide turned.', 2),
              ],
            );
          },
        );

        test(
          'when "tide" is looked for, '
          "then the newest line says when it was said, that it's the agent's, and where the word stands.",
          () async {
            final found = await world.found('tide');

            final ChatSaid(:newest, :said, at: saidAt) = found.first;
            expect(
              (newest.kind, said, saidAt),
              (
                ChatFoundKind.agent,
                ChatFoundKind.agent,
                at(5),
              ),
            );
            expect(
              newest.text.substring(
                newest.marks.single.start,
                newest.marks.single.end,
              ),
              'tide',
            );
          },
        );

        test(
          'when "lighthouse" is looked for, which nobody said, '
          'then no chat is found, and its last word says it looked through them all.',
          () async {
            final told = await world.toldOf('lighthouse');

            expect(SaidWorld.foundIn(told), isEmpty);
            expect(told.last.done, isTrue);
          },
        );

        test(
          'when one more message says "tide" and it is looked for before it is kept, '
          'then its chat is found with that message, and with one more.',
          () async {
            await chats.write(harbor, [
              claudeReply('h3', 'High tide now.', at(6), tokens: 9),
            ], read: () => chats.latestIs(harbor, 'High tide now.'));

            final found = await world.found('tide');

            final chat = found.singleWhere(
              (chat) => chat.chatId == harbor.chatId,
            );
            expect((chat.newest.itemId, chat.count), ('h3', 3));
          },
        );

        test(
          'when the one that said "No boats today." says "tide" last and it is looked for before that is kept, '
          'then it is found first, before those whose words are kept.',
          () async {
            await chats.write(atlas, [
              claudeReply('a2', 'Low tide at six.', at(6), tokens: 9),
            ], read: () => chats.latestIs(atlas, 'Low tide at six.'));

            final found = await world.found('tide');

            expect(
              [for (final chat in found) (chat.chatId, chat.newest.itemId)],
              [
                (atlas.chatId, 'a2'),
                (tide.chatId, 't1'),
                (harbor.chatId, 'h2'),
              ],
            );
          },
        );

        test(
          "when an agent's own token asks chats.findSaid for \"table\", "
          'then it is refused, and told of no chat.',
          () async {
            RuddrServices.finds = world.finds;
            addTearDown(() => RuddrServices.finds = null);
            final told = <ChatsFound>[];
            Object? refused;

            await untilDone(
              endpoints.chats
                  .findSaid(asAgent(builder), 'table')
                  .forEach(told.add)
                  .onError<Object>((error, _) => refused = error),
              'the search to end',
            );

            expect(
              refused,
              isA<AgentException>().having(
                (refusal) => refusal.kind,
                'its kind',
                AgentErrorKind.unauthorized,
              ),
            );
            expect(told, isEmpty);
          },
        );

        test(
          'when the first chat was archived and "tide" is looked for, '
          'then it is found all the same.',
          () async {
            final compactor = Compactor(
              agents: chats.chats.agents,
              transcripts: chats.chats.transcripts,
              list: chats.chats.list,
              log: CompactionLog(withSession: chats.chats.withSession),
            );
            addTearDown(compactor.close);
            final pauses = Pauses(
              agents: chats.chats.agents,
              list: chats.chats.list,
              compactor: compactor,
              team: chats.chats.team,
            );
            addTearDown(pauses.close);
            await pauses.archive(harbor.chatId);
            await until(
              () => chats.chats.list.rowOf(harbor.chatId)?.archivedAt != null,
              what: "the chat's row archived",
            );

            final found = await world.found('tide');

            expect(
              found.map((chat) => chat.chatId),
              contains(harbor.chatId),
            );
          },
        );

        test(
          "when the first chat's transcript is deleted, as its agent does after some weeks, and \"tide\" is looked for, "
          'then the chat is still found.',
          () async {
            await File(harbor.path).delete();

            final found = await world.found('tide');

            expect(found.map((chat) => chat.chatId), [
              tide.chatId,
              harbor.chatId,
            ]);
          },
        );

        test(
          'when the same device types "tide t" as "tide" is still looked for, '
          'then the first search ends with no last word, and the second finds the one that says both.',
          () async {
            final first = world.toldOf('tide', app: 1);
            final second = world.toldOf('tide t', app: 1);

            final [cut, whole] = await Future.wait([first, second]);

            expect(cut.any((told) => told.done), isFalse);
            expect(whole.last.done, isTrue);
          },
        );

        test(
          'when your app looks for "table" through chats.findSaid, '
          'then it is told the chat that says it, and that all is looked through.',
          () async {
            RuddrServices.finds = world.finds;
            addTearDown(() => RuddrServices.finds = null);

            final told = await untilDone(
              endpoints.chats.findSaid(asOwner(builder), 'table').toList(),
              'the search to end',
            );

            expect(
              SaidWorld.foundIn(told).map((chat) => chat.chatId),
              [tide.chatId],
            );
            expect(told.last.done, isTrue);
          },
        );
      },
    );

    group(
      'Given a chat that said "The tide is in." at 15:01 and "The tide turned." at 15:03, both kept, and "High tide now." at 15:06 since,',
      () {
        late ThreadChat harbor;

        setUp(() async {
          harbor = await chatSaying(chats, 'harbor', [
            ('h1', 'The tide is in.', at(1)),
            ('h2', 'The tide turned.', at(3)),
          ]);
        });

        /// Keeps what it said so far in [world], then has it say the last.
        Future<void> saysOneMoreSince(SaidWorld world) async {
          await world.keepsAll();
          await chats.write(harbor, [
            claudeReply('h3', 'High tide now.', at(6), tokens: 9),
          ], read: () => chats.latestIs(harbor, 'High tide now.'));
        }

        test(
          'when "tide" is looked for and the kept words answer last, '
          'then the chat is told once, with all three and the last of them.',
          () async {
            final world = await SaidWorld.keptLast(chats);
            await saysOneMoreSince(world);

            final told = await world.toldOf('tide');

            expect(
              [
                for (final chat in SaidWorld.namedIn(told))
                  (chat.chatId, chat.newest.itemId, chat.count),
              ],
              [(harbor.chatId, 'h3', 3)],
            );
          },
        );

        test(
          'when "tide" is looked for and what it said since answers last, '
          'then the chat is told once, with all three and the last of them.',
          () async {
            final world = await SaidWorld.keptFirst(chats);
            await saysOneMoreSince(world);

            final told = await world.toldOf('tide');

            expect(
              [
                for (final chat in SaidWorld.namedIn(told))
                  (chat.chatId, chat.newest.itemId, chat.count),
              ],
              [(harbor.chatId, 'h3', 3)],
            );
          },
        );
      },
    );

    group(
      'Given a chat that said "The tide is in." at 15:01 and one that said "A tide table." at 15:05, neither kept yet, as on the first start with Find,',
      () {
        late ThreadChat harbor;
        late ThreadChat tide;

        setUp(() async {
          harbor = await chatSaying(chats, 'harbor', [
            ('h1', 'The tide is in.', at(1)),
          ]);
          tide = await chatSaying(chats, 'tide', [
            ('t1', 'A tide table.', at(5)),
          ]);
          await world.keepsNone();
        });

        test(
          'when "tide" is looked for, '
          'then both are found all the same, the latest first.',
          () async {
            final found = await world.found('tide');

            expect(found.map((chat) => chat.chatId), [
              tide.chatId,
              harbor.chatId,
            ]);
          },
        );

        test(
          'when "tide" is looked for, '
          "then with the first found it says it has looked back to the other's last message.",
          () async {
            final told = await world.toldOf('tide');

            final first = told.firstWhere((told) => told.chats.isNotEmpty);
            final next = told
                .skipWhile((told) => told != first)
                .firstWhere((told) => told.lookedBackTo != at(5));
            expect(next.lookedBackTo, at(1));
          },
        );

        test(
          "when the first chat's transcript was deleted and \"tide\" is looked for, "
          'then the other is found, and the search ends with its last word.',
          () async {
            await File(harbor.path).delete();

            final told = await world.toldOf('tide');

            expect(
              SaidWorld.foundIn(told).map((chat) => chat.chatId),
              [tide.chatId],
            );
            expect(told.last.done, isTrue);
          },
        );
      },
    );

    group(
      'Given a chat that said "The tide is in.", kept, its transcript deleted since, and its server started again, which has listed no chat yet, hc\'s first word still to come,',
      () {
        late ThreadChat harbor;
        late FakeHcCore core;
        late FakeHcClient waiting;
        late ChatWorld again;
        late SaidWorld saidAgain;

        /// Hc's first word comes, by which the server lists its chats.
        Future<void> lists() async {
          core.holdSubscribeReply = false;
          waiting.drop();
          await untilDone(again.list.ready, 'the chats to be listed');
        }

        setUp(() async {
          harbor = await chatSaying(chats, 'harbor', [
            ('h1', 'The tide is in.', at(1)),
          ]);
          await world.keepsAll();
          await world.kept.close();
          await chats.close();
          await File(harbor.path).delete();
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          core.holdSubscribeReply = true;
          final subscribing = core.nextSubscriber();
          late ThreadService threads;
          again = await ChatWorld.start(
            builder,
            core: core,
            waitsForHc: false,
            beforeRows: (world) async {
              threads = ThreadService(
                directory: chats.directory.path,
                withSession: world.withSession,
                agents: world.agents,
                transcripts: world.transcripts,
                team: world.team,
                list: world.list,
              );
              await threads.start();
            },
          );
          addTearDown(threads.close);
          waiting = await subscribing;
          saidAgain = await SaidWorld.over(
            again,
            threads: threads,
            folder: world.kept.folder,
          );
        });

        group(
          'when "tide" is looked for, the chats are listed, and then how far their words are kept is read,',
          () {
            late List<ChatsFound> toldUnlisted;
            late List<ChatsFound> toldListed;
            late List<ChatsFound> told;

            setUp(() async {
              told = [];
              final ended = Completer<void>();
              saidAgain.finds
                  .findSaid('tide')
                  .listen(told.add, onDone: ended.complete);
              await pumpEventQueue();
              toldUnlisted = [...told];
              await lists();
              await pumpEventQueue();
              toldListed = [...told];
              await saidAgain.keepsAll();
              await untilDone(ended.future, 'the search to end');
            });

            test(
              'then it tells nothing before it has both, no last word either.',
              () {
                expect(toldUnlisted, isEmpty);
                expect(toldListed, isEmpty);
              },
            );

            test(
              'then the chat is found by its kept words, and the search ends with its last word.',
              () {
                expect(
                  [
                    for (final chat in SaidWorld.foundIn(told))
                      (chat.chatId, chat.newest.text),
                  ],
                  [(harbor.chatId, 'The tide is in.')],
                );
                expect(told.last.done, isTrue);
              },
            );
          },
        );

        group(
          'when "tide" is looked for, how far their words are kept is read, and then the chats are listed,',
          () {
            late List<ChatsFound> toldUnlisted;
            late List<ChatsFound> told;

            setUp(() async {
              told = [];
              final ended = Completer<void>();
              saidAgain.finds
                  .findSaid('tide')
                  .listen(told.add, onDone: ended.complete);
              await saidAgain.kept.read([harbor.chatId]);
              await pumpEventQueue();
              toldUnlisted = [...told];
              await lists();
              await untilDone(ended.future, 'the search to end');
            });

            test('then it tells nothing before they are listed.', () {
              expect(toldUnlisted, isEmpty);
            });

            test('then the chat is found by its kept words.', () {
              expect(
                [for (final chat in SaidWorld.foundIn(told)) chat.chatId],
                [harbor.chatId],
              );
            });
          },
        );

        test(
          'when "tide" is looked for in that chat, and then how far its words are kept is read, '
          'then it is found by them, with no chat listed.',
          () async {
            final search = saidAgain.finds.find(harbor.chatId, 'tide').toList();
            await pumpEventQueue();
            await saidAgain.kept.read([harbor.chatId]);

            final told = await untilDone(search, 'the search to end');

            expect(
              [
                for (final each in told)
                  for (final item in each.items) item.text,
              ],
              ['The tide is in.'],
            );
            expect(again.list.isReady, isFalse);
          },
        );

        test(
          'when "tide" is looked for and the server stops before it lists them, '
          'then the search ends without its last word.',
          () async {
            final search = saidAgain.toldOf('tide');
            await pumpEventQueue();
            await again.list.close();

            final told = await search;

            expect(told, isEmpty);
          },
        );
      },
    );

    group(
      'Given a chat whose agent took your ask of a review, your note there with quay.png, and your "Look at this" with chart.png as one message, whose line names both paths,',
      () {
        const note =
            'pr-harbor-11 note n1 on lib/berth.dart:1 · “Too long” · '
            "[image 1] is this message's image 1";
        late ThreadChat chat;
        late SaidWorld said;

        setUp(() async {
          final images = ChatImages(
            directory: '${(await scratchFolder()).path}/images',
            now: () => at(0),
          );
          final pictured = await ThreadWorld.start(
            builder,
            now: () => at(0),
            images: images,
            pasteHold: const Duration(seconds: 1),
          );
          said = await SaidWorld.over(
            pictured.chats,
            threads: pictured.threads,
          );
          chat = await pictured.claudeChat(session: 'pictured');
          final quay = images.save(chat.chatId, [
            ChatImage(name: 'quay.png', bytes: png),
          ]).single;
          final agents = pictured.chats.agents;
          await agents.sendToChat(
            chat.chatId,
            '',
            after: askNote('$note\n$quay'),
          );
          await agents.sendToChat(
            chat.chatId,
            'Look at this',
            images: [ChatImage(name: 'chart.png', bytes: png)],
          );
          final chart = (await images.kept(
            chat.chatId,
          )).keys.singleWhere((id) => id.endsWith('chart.png'));
          await pictured.write(chat, [
            claudeImagePrompt(
              'both',
              '[Image #1]${askNote(note)}[Image #2]Look at this',
              at(1),
              images: 2,
              prompt: 'prompt-1',
            ),
            claudeImageSources(
              'sources',
              [quay, images.pathOf(chat.chatId, chart)],
              at(1),
              prompt: 'prompt-1',
            ),
          ], read: () => pictured.toldItem(chat, 'both'));
        });

        test(
          'when "quay" is looked for in its kept words, '
          'then your message isn\'t found by the note\'s image (S919).',
          () async {
            await said.keepsAll();
            final found = await said.found('quay');

            expect(found, isEmpty);
          },
        );

        test(
          'when "quay" is looked for in what isn\'t kept yet, '
          'then your message isn\'t found by the note\'s image (S919).',
          () async {
            await said.keepsNone();
            final found = await said.found('quay');

            expect(found, isEmpty);
          },
        );

        test(
          'when "chart" is looked for in its kept words, '
          'then your message is found by its own image (S919).',
          () async {
            await said.keepsAll();
            final found = await said.found('chart');

            final newest = found.single.newest;
            expect(
              (newest.itemId, newest.kind, newest.text),
              ('both', ChatFoundKind.attached, 'chart.png'),
            );
          },
        );
      },
    );

    group(
      'Given a chat whose thread "Fixed notes" holds your "Which moorings?" and its answer "The north ones.", and what its agent wrote there with ruddr thread, "Two buoys drifted.", all kept,',
      () {
        late ThreadChat chat;
        late ChatThread thread;

        setUp(() async {
          chat = await chats.claudeChat();
          thread = await chats.threads.begin(
            chat.chatId,
            'Which moorings?',
            topic: 'Fixed notes',
          );
          await chats.write(chat, [
            claudePrompt(
              'p1',
              '[thread t1 · Fixed notes] Which moorings?',
              at(1),
            ),
            claudeReply('r1', 'The north ones.', at(2), tokens: 9),
            claudeTurnEnd('e1', at(3)),
            claudePrompt('p2', 'Good night.', at(4)),
            claudeReply('r2', 'Good night!', at(5), tokens: 9),
            claudeTurnEnd('e2', at(6)),
          ], read: () => chats.latestIs(chat, 'Good night!'));
          await chats.threads.reply(
            chat.token,
            't1',
            'Two buoys drifted.',
          );
          await world.keepsAll();
        });

        test(
          'when "north" is looked for, '
          "then the chat is found by the thread's line, with the words said in it, its agent's.",
          () async {
            final found = await world.found('north');

            final ChatSaid(:chatId, :newest, :said) = found.single;
            expect(
              (chatId, newest.itemId, newest.kind, newest.text, said),
              (
                chat.chatId,
                'thread:${thread.id}',
                ChatFoundKind.thread,
                'The north ones.',
                ChatFoundKind.agent,
              ),
            );
          },
        );

        test(
          'when "moorings" is looked for, '
          'then what you asked there is found with no word of the mark it was sent with.',
          () async {
            final found = await world.found('moorings');

            final ChatSaid(:newest, :said) = found.single;
            expect(
              (newest.itemId, newest.text, said),
              (
                'thread:${thread.id}',
                'Which moorings?',
                ChatFoundKind.yours,
              ),
            );
          },
        );

        test(
          'when "buoys" is looked for, '
          "then what its agent wrote there with ruddr thread is found by the thread's line.",
          () async {
            final found = await world.found('buoys');

            final newest = found.single.newest;
            expect(
              (newest.itemId, newest.kind, newest.text),
              (
                'thread:${thread.id}',
                ChatFoundKind.thread,
                'Two buoys drifted.',
              ),
            );
          },
        );

        test(
          'when "night" is looked for, said in the chat after the thread, '
          "then it is found by its own line, not the thread's.",
          () async {
            final found = await world.found('night');

            expect((found.single.newest.itemId, found.single.count), ('r2', 2));
          },
        );

        test(
          "when \"north\" is looked for in the chat's own Find, "
          'then the same line is found.',
          () async {
            final told = await untilDone(
              world.finds.find(chat.chatId, 'north').toList(),
              'the search to end',
            );

            final item = [for (final each in told) ...each.items].single;
            expect(
              (item.itemId, item.kind, item.text),
              (
                'thread:${thread.id}',
                ChatFoundKind.thread,
                'The north ones.',
              ),
            );
          },
        );
      },
    );

    test(
      'Given a chat that said "As observações da maré.", kept, '
      'when "observacoes" is looked for, with no accent, '
      'then it is found, its word marked as it is written.',
      () async {
        await chatSaying(chats, 'harbor', [
          ('h1', 'As observações da maré.', at(1)),
        ]);
        await world.keepsAll();

        final found = await world.found('observacoes');

        final ChatFoundItem(:text, :marks) = found.single.newest;
        expect(
          text.substring(marks.single.start, marks.single.end),
          'observações',
        );
      },
    );

    test(
      'Given a chat whose command printed "moorings: 14" and whose agent said "Fourteen of them.", kept, '
      'when "moorings" is looked for, '
      'then no chat is found, as nobody said it.',
      () async {
        final chat = await chats.claudeChat();
        await chats.write(chat, [
          claudeToolUse('c1', 'Bash', {'command': 'count moorings'}, at(1)),
          claudeOutput('o1', 'c1', 'moorings: 14', at(2)),
          claudeReply('r1', 'Fourteen of them.', at(3), tokens: 9),
        ], read: () => chats.latestIs(chat, 'Fourteen of them.'));
        await world.keepsAll();

        final found = await world.found('moorings');

        expect(found, isEmpty);
      },
    );

    group(
      'Given a chat that said "The tide is in." and one that said "A tide table.", both kept, and a search for "tide" that has listed them, the first deleted since,',
      () {
        late DecisionWorld decisions;
        late SaidWorld said;
        late AgentView deleted;
        late AgentView other;
        late Future<List<ChatsFound>> search;
        late Completer<void> goingOn;

        setUp(() async {
          decisions = await DecisionWorld.start(builder);
          final chats = decisions.chats;
          Future<AgentView> saying(String id, String words) async {
            final agent = await chats.launch();
            final path = '${(await scratchFolder()).path}/$id.jsonl';
            await writeLines(path, [claudeReply(id, words, at(1), tokens: 9)]);
            await chats.labelSession(agent.id, sessionId: id, path: path);
            return agent;
          }

          deleted = await saying('h1', 'The tide is in.');
          other = await saying('t1', 'A tide table.');
          final listed = Completer<void>();
          final goesOn = goingOn = Completer<void>();
          said = await SaidWorld.over(
            chats,
            look: (ask, {required told, required over}) {
              listed.complete();
              void Function()? stop;
              goesOn.future.then(
                (_) => stop = KeptLook.start(ask, told: told, over: over),
              );
              return () => stop?.call();
            },
          );
          await said.keepsAll();
          search = said.toldOf('tide');
          await untilDone(listed.future, 'the search to list the chats');
          await ChatDeletes(
            agents: chats.agents,
            list: chats.list,
            transcripts: chats.transcripts,
            asks: chats.asks,
            decisions: decisions.decisions,
            words: said.kept,
          ).delete(deleted.chatId);
        });

        test(
          'when the search goes on, '
          'then the other alone is found, and it ends with its last word.',
          () async {
            goingOn.complete();

            final told = await search;

            expect(
              SaidWorld.foundIn(told).map((chat) => chat.chatId),
              [other.chatId],
            );
            expect(told.last.done, isTrue);
          },
        );

        test(
          "when the data folder is looked at, "
          "then nothing said in the deleted chat is kept, and the other's is.",
          () {
            final kept = [
              for (final chat in [deleted, other])
                File(said.kept.pathOf(chat.chatId)).existsSync(),
            ];

            expect(kept, [false, true]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
