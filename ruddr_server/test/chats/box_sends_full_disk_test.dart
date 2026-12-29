import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show Ended;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/disk_writes.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/filling_disk.dart';
import '../projects/support/folders.dart';
import '../support/sessions.dart';
import 'support/box_world.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// A message and the box it empties are kept together, or not at all, whichever
/// write your PC's disk refuses, a restart in between included (S802).
void main() {
  final disk = FillingDisk();

  withServerpod(
    'A box whose words are sent as the disk fills',
    (builder, endpoints) {
      setUp(disk.start);

      group('Given "Use the wider layout." in a decision\'s box,', () {
        const text = 'Use the wider layout.';
        late BoxWorld boxes;
        late DraftPlace box;
        late String folder;

        Future<DecisionEntry> sendNote(String words, {DraftPlace? from}) =>
            endpoints.decisions.note(
              asOwner(builder),
              box.id,
              1,
              'q',
              words,
              sendId: 'layout-note',
              box: from,
            );

        /// The notes the decision's thread's file holds.
        List<String> notes() {
          final file = File('$folder/thread.jsonl');
          return file.existsSync() ? file.readAsLinesSync() : const [];
        }

        setUp(() async {
          boxes = await BoxWorld.start(builder);
          final coordinator = await boxes.world.coordinatorOf('atlas');
          await boxes.world.decisions.open(
            coordinator.token,
            topic: 'layout',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Which layout?\n## A. Narrow\n## B. Wide',
          );
          final decision = (await boxes.world.rowsOf(coordinator)).single;
          folder = '${boxes.world.directory}/${decision.folder}';
          box = decisionBox(decision.id!);
          await boxes.drafts.set(box, text);
        });

        group('when you send it on a full disk, which then has room,', () {
          late Object? refused;
          late List<String> kept;
          late String? draft;

          setUp(() async {
            await disk.fills();
            refused = await sendNote(
              text,
              from: box,
            ).then<Object?>((_) => null, onError: (Object error) => error);
            await disk.hasRoom();
            await boxes.restart();
            kept = notes();
            draft = (await boxes.device()).boxAt(box)?.text;
          });

          test('then the send is refused, as the disk is full.', () {
            expect(
              refused,
              isA<AgentException>().having(
                (error) => error.message,
                'message',
                DiskWrites.refusal(full: true).message,
              ),
            );
          });

          test('then no note is kept.', () {
            expect(kept, isEmpty);
          });

          test('then the box holds its words.', () {
            expect(draft, text);
          });
        });

        test('when the note\'s own file is refused, and the server restarts, '
            'then the box holds its words.', () async {
          // Where the thread's file is written, nothing can be.
          await Directory('$folder/thread.jsonl.part').create();
          await expectLater(
            sendNote(text, from: box),
            throwsA(isA<FileSystemException>()),
          );

          await boxes.restart();

          expect((await boxes.device()).boxAt(box)?.text, text);
        });

        group('when the disk fills once the note is kept,', () {
          setUp(
            () => RuddrServices.sentFrom(box, 'layout-note', () async {
              final note = await sendNote(text);
              await disk.fills();
              return note;
            }),
          );

          test('then a device that opens finds the box empty.', () async {
            // Another box's write waits for this one's, refused or not.
            await boxes.drafts
                .set(appBox('after it'), 'Last.')
                .then<void>((_) {}, onError: (Object _) {});

            expect((await boxes.device()).boxAt(box)?.text ?? '', '');
          });

          test(
            'then it\'s empty once the server restarted and the disk has room.',
            () async {
              await boxes.restart();
              await disk.hasRoom();

              expect((await boxes.device()).boxAt(box)?.text ?? '', '');
            },
          );
        });

        test(
          'when you send the decision note, type a new draft on the phone and the disk fills before the original draft clears, '
          'then the new draft survives a server restart.',
          () async {
            const newer = 'Check the contrast too.';
            await RuddrServices.sentFrom(box, 'layout-note', () async {
              final note = await sendNote(text);
              await boxes.drafts.set(box, newer);
              await disk.fills();
              return note;
            });
            await boxes.restart();
            await disk.hasRoom();
            final phone = await boxes.device();

            expect(phone.boxAt(box)?.text, newer);
          },
        );
      });

      test(
        'Given the project tide, and "Fit a new belt" in the box of its new note, '
        'when a note is made of those words, the disk fills before its box is emptied, and the server restarts, '
        'then the box is empty.',
        () async {
          final boxes = await BoxWorld.start(builder);
          final projects = ProjectService(
            withSession: boxes.world.chats.withSession,
          );
          await projects.start();
          final tide = (await projects.projectFor(
            await scratchFolder('tide'),
          ))!;
          final box = DraftPlace(
            kind: DraftPlaceKind.project,
            id: tide,
            key: 'note',
          );
          await boxes.drafts.set(box, 'Fit a new belt');

          await RuddrServices.sentFrom(box, null, () async {
            final note = await projects.setWords(
              '2a9c8d3e-4f50-4a61-8b7c-9d0e1f2a3b02',
              tide,
              'Fit a new belt',
            );
            await disk.fills();
            return note;
          });
          await boxes.restart();
          await disk.hasRoom();

          expect((await boxes.device()).boxAt(box)?.text ?? '', '');
        },
      );

      test('Given a chat with the draft "Fix the parser", '
          'when you send it, the draft\'s own clear is refused by a full disk, and the server restarts, '
          'then the chat has no draft.', () async {
        final before = await PauseWorld.start(builder);
        final (agent, _) = await idleChat(before, 'draft-on-a-full-disk');
        await before.agents.setDraft(agent.chatId, 'Fix the parser');
        final left = (await Chat.db.findById(builder.build(), agent.chatId))!;

        await before.agents.sendToChat(
          agent.chatId,
          'Fix the parser',
          sendId: 'parser-1',
        );
        await until(
          () => before.agents.draftOf(agent.chatId)!.text.isEmpty,
          what: 'the draft to clear in the running server',
        );
        await before.close();
        // Its row as it was, the write that cleared it never stored.
        await Chat.db.updateRow(
          builder.build(),
          left,
          columns: (t) => [t.draft, t.draftAt, t.draftVersion],
        );
        final after = await PauseWorld.start(
          builder,
          core: before.core,
          terminals: before.terminals,
        );

        expect(after.agents.draftOf(agent.chatId)!.text, '');
      });

      test('Given an ended chat with the draft "Fix the parser", '
          'when you send it and a phone writes "And the lexer" while the server reads the session to resume, '
          'then the newer draft stays.', () async {
        final looking = Completer<void>();
        final sessionRead = Completer<void>();
        addTearDown(() {
          if (!sessionRead.isCompleted) sessionRead.complete();
        });
        final firstSend = Object();
        final world = await PauseWorld.start(
          builder,
          agentSessions: <T>(Future<T> Function(Session) action) async {
            if (Zone.current[firstSend] == true && !looking.isCompleted) {
              looking.complete();
              await untilDone(sessionRead.future, 'the read let go on');
            }
            return action(builder.build());
          },
        );
        final (agent, _) = await idleChat(world, 'draft-before-resume');
        world.terminals.exit(agent.id);
        await world.agents.until(
          agent.chatId,
          (record) => record.stand is Ended,
          timeout: hangAfter,
        );
        await world.agents.setDraft(agent.chatId, 'Fix the parser');

        final sending = runZoned(
          () => world.agents.sendToChat(agent.chatId, 'Fix the parser'),
          zoneValues: {firstSend: true},
        );
        await untilDone(looking.future, 'the read of the session to resume');
        await world.agents.setDraft(agent.chatId, 'And the lexer');
        sessionRead.complete();
        await sending;
        await world.close();

        final chat = await Chat.db.findById(builder.build(), agent.chatId);
        expect(chat!.draft, 'And the lexer');
      });

      test('Given a chat with the draft "Fix the parser", '
          'when you send it, and write "And the lexer" on your phone as the message is kept, '
          'then the chat\'s draft is "And the lexer".', () async {
        late final PauseWorld world;
        late final int chatId;
        var isSending = false;
        world = await PauseWorld.start(
          builder,
          agentSessions: <T>(Future<T> Function(Session) action) async {
            final done = await action(builder.build());
            if (isSending &&
                await SentMessage.db.count(
                      builder.build(),
                      where: (t) => t.sendId.equals('parser-2'),
                    ) >
                    0) {
              isSending = false;
              await world.agents.setDraft(chatId, 'And the lexer');
            }
            return done;
          },
        );
        final (agent, _) = await idleChat(world, 'draft-from-the-phone');
        chatId = agent.chatId;
        await world.agents.setDraft(chatId, 'Fix the parser');

        isSending = true;
        await world.agents.sendToChat(
          chatId,
          'Fix the parser',
          sendId: 'parser-2',
        );
        await world.close();

        final kept = await Chat.db.findById(builder.build(), chatId);
        expect(kept!.draft, 'And the lexer');
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
    databaseInterceptor: (_, database) => disk.under(database),
  );
}
