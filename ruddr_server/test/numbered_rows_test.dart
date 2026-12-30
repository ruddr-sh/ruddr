import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/numbered_rows.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import 'calls/support/call_world.dart';
import 'chats/support/chat_world.dart';
import 'chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'decisions/support/decision_world.dart';
import 'hc/support/waits.dart';
import 'integration/test_tools/serverpod_test_tools.dart';
import 'team/support/team_support.dart';
import 'threads/support/thread_world.dart';
import 'transcripts/support/fixtures.dart';
import 'units/support/unit_world.dart';

DateTime at(int minute) => DateTime.utc(2026, 12, 29, 9, minute);

/// A row's number is given once (S978), where something still names the row by
/// it past its end: what's late for one that went, as a write, a file's delete
/// or a call that stands, reaches no other. Each place that names one so, by
/// the meeting made on purpose; a held message's own are in
/// `chats/held_ids_test.dart` and `agents/box_end_test.dart` (S857).
void main() {
  withServerpod(
    'A row numbered once',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// Opens a decision on [topic] that [caller]'s agent waits on. Returns its
      /// row's number (mechanics only).
      Future<int> asks(
        DecisionWorld world,
        Teammate caller,
        String topic,
      ) async {
        await world.decisions.open(
          caller.token,
          topic: topic,
          kind: DecisionKind.one,
          waits: true,
          markdown: '# Where does the window go?\n## A. Beside the chat',
        );
        return (await world.rowsOf(caller)).last.id!;
      }

      /// Has [caller]'s agent, at work, ask you on [topic] and end its turn on
      /// it. Returns the decision's row's number (mechanics only).
      Future<int> asksAndWaits(
        CallWorld world,
        Teammate caller,
        String topic,
      ) async {
        await world.statusOf(caller.agent, 'working');
        final decision = await asks(world.decisions, caller, topic);
        await world.endTurnOf(caller.agent);
        await world.calls.settled;
        return decision;
      }

      /// The decisions that [caller]'s chat called you for, by their rows'
      /// numbers, as the calls' rows keep them.
      Future<List<int?>> calledBy(Teammate caller) async => [
        for (final call in await Call.db.find(
          builder.build(),
          where: (t) => t.chatId.equals(caller.chatId),
          orderBy: (t) => t.id,
        ))
          call.decisionId,
      ];

      group(
        'Given projects atlas and harbor, and a decision of atlas\'s that called you,',
        () {
          late CallWorld world;
          late Teammate atlas;
          late Teammate harbor;
          late int projectId;

          setUp(() async {
            world = await CallWorld.start(builder, typesNotes: true);
            atlas = await world.decisions.coordinatorOf('atlas');
            harbor = await world.decisions.coordinatorOf('harbor');
            projectId = world.decisions.projectOf(atlas);
            await asksAndWaits(world, atlas, 'shell');
          });

          test(
            'when atlas is deleted, '
            'then its call goes with its decision.',
            () async {
              await world.decisions.decisions.forgetProject(projectId);
              await world.calls.settled;

              expect(await calledBy(atlas), isEmpty);
            },
          );

          test(
            'when atlas is deleted, and harbor\'s agent asks you next, '
            'then that calls you too.',
            () async {
              await world.decisions.decisions.forgetProject(projectId);
              final next = await asksAndWaits(world, harbor, 'picker');

              expect(await calledBy(harbor), [next]);
            },
          );

          test(
            'when atlas is deleted while the calls are stopped, and they start again, '
            'then its call goes.',
            () async {
              await world.stop();
              await world.decisions.decisions.forgetProject(projectId);
              await world.restart();
              await world.calls.settled;

              expect(await calledBy(atlas), isEmpty);
            },
          );

          test(
            'when atlas is deleted while the calls are stopped, they start again, and harbor\'s agent asks you next, '
            'then that calls you too.',
            () async {
              await world.stop();
              await world.decisions.decisions.forgetProject(projectId);
              await world.restart();
              final next = await asksAndWaits(world, harbor, 'picker');

              expect(await calledBy(harbor), [next]);
            },
          );
        },
      );

      test(
        'Given a coordinator\'s wake "1 gap" going in, and "2 gaps", which took its place meanwhile, '
        'when "1 gap" is in, '
        'then "2 gaps" is owed still.',
        () async {
          final world = await UnitWorld.start(builder, team: quietTeam);
          final chatId = (await world.coordinator()).chatId;
          final first = await world.units.wakeWith(
            chatId,
            '1 gap',
            (_, _) async {},
          );
          await world.units.wakeWith(
            chatId,
            '1 more gap',
            (_, _) async {},
            over: (id: first.id, line: '2 gaps'),
          );

          await world.units.given([first.id]);

          final owed = await UnitLine.db.find(
            builder.build(),
            where: (t) => t.chatId.equals(chatId) & t.toldAt.equals(null),
          );
          expect([for (final line in owed) line.line], ['2 gaps']);
        },
      );

      group(
        'Given a new chat that hc refused, its row gone and its pictures yet to go, and another started since with the picture gauge.png,',
        () {
          late Completer<void> goesOn;
          late Future<void> refused;
          late Directory pictures;

          setUp(() async {
            final rowGone = Completer<void>();
            final goes = goesOn = Completer<void>();
            addTearDown(() {
              if (!goes.isCompleted) goes.complete();
            });

            /// The agents' sessions, on a disk that's slow to answer once a
            /// chat's row went.
            Future<T> sessions<T>(
              Future<T> Function(Session session) action,
            ) async {
              final given = await action(builder.build());
              if (given is Chat && !rowGone.isCompleted) {
                final row = await Chat.db.findById(builder.build(), given.id!);
                if (row == null) {
                  rowGone.complete();
                  await untilDone(goes.future, 'the slow disk');
                }
              }
              return given;
            }

            final images = '${(await scratchFolder()).path}/images';
            final world = await ChatWorld.start(
              builder,
              images: ChatImages(directory: images),
              agentSessions: sessions,
            );
            final request = LaunchRequest(
              kind: AgentKind.claude,
              cwd: (await scratchFolder()).path,
              task: 'Is it worn?',
              images: [pngImage('gauge.png')],
            );
            world.terminals.refuseRun = 'spawn_failed';
            refused = world.agents
                .launch(request)
                .then<void>((_) {}, onError: (Object _) {});
            await untilDone(rowGone.future, 'the refused chat\'s row to go');
            world.terminals.refuseRun = null;
            final next = await untilDone(
              world.agents.launch(request),
              'the next chat\'s start',
            );
            pictures = Directory('$images/${next.chatId}');
          });

          test(
            'when the first\'s pictures go, '
            'then the other keeps its own.',
            () async {
              goesOn.complete();
              await untilDone(refused, 'the refused start');

              expect(
                pictures.existsSync() ? pictures.listSync() : const [],
                hasLength(1),
              );
            },
          );
        },
      );

      test(
        'Given your thread on the words "under Fixed", which hc refused, its row gone as the server stopped and its file left, '
        'when you start a thread from that whole answer, and the server starts again, '
        'then it carries no words.',
        () async {
          int? dying;
          var shown = false;

          /// The threads' sessions, of a server that stops as soon as the row of
          /// a thread shown in chat [dying] went.
          Future<T> sessions<T>(
            Future<T> Function(Session session) action,
          ) async {
            final given = await action(builder.build());
            if (dying case final chatId?) {
              final rows = await ChatThread.db.count(
                builder.build(),
                where: (t) => t.chatId.equals(chatId),
              );
              if (rows == 0 && shown) throw StateError('the server stopped');
              shown = rows > 0;
            }
            return given;
          }

          final before = await ThreadWorld.start(
            builder,
            now: () => at(5),
            threadSessions: sessions,
          );
          final chat = await before.claudeChat();
          await before.write(chat, [
            claudePrompt('p1', 'Shall the notes list the fixes?', at(1)),
            claudeReply('r1', 'They do, under Fixed.', at(2), tokens: 9),
            claudeTurnEnd('e1', at(3)),
          ], read: () => before.latestIs(chat, 'They do, under Fixed.'));
          before.chats.terminals.refuseSend = 'finished';
          dying = chat.chatId;
          await untilDone(
            before.threads
                .begin(
                  chat.chatId,
                  'And the docs?',
                  fromItem: 'r1',
                  words: QuotedWords(text: 'under Fixed', start: 9),
                )
                .then<void>((_) {}, onError: (Object _) {}),
            'the refused start',
          );
          await before.close();
          final next = await ThreadWorld.start(
            builder,
            now: () => at(6),
            directory: before.directory,
            hcTerminals: before.chats.terminals.records.values.toList(),
          );

          await untilDone(
            next.threads.begin(chat.chatId, 'And the docs?', fromItem: 'r1'),
            'the thread\'s start',
          );
          await next.close();
          final last = await ThreadWorld.start(
            builder,
            now: () => at(7),
            directory: before.directory,
            hcTerminals: next.chats.terminals.records.values.toList(),
          );

          expect(
            [
              for (final thread in last.threads.threadsOf(chat.chatId))
                thread.words?.text,
            ],
            [null],
          );
        },
      );

      test(
        'Given a database put back from a backup made before the numbers were counted, with a call for a decision of a project deleted then, numbered past every one there, '
        'when the next decision is opened, '
        'then its number is past that one.',
        () async {
          final world = await DecisionWorld.start(builder);
          final caller = await world.coordinatorOf('atlas');
          final gone = await asks(world, caller, 'shell') + 5;
          await Call.db.insertRow(
            builder.build(),
            Call(
              type: CallType.decision,
              item: '$gone',
              chatId: caller.chatId,
              decisionId: gone,
              at: at(0),
            ),
          );
          await RowNumber.db.deleteWhere(
            builder.build(),
            where: (t) => t.id.notEquals(null),
          );

          final next = await asks(world, caller, 'picker');

          expect(next, greaterThan(gone));
        },
      );

      test(
        'Given a database from before numbers were counted, with a call for the last decision of a deleted project, '
        'when calls start and another project asks, '
        'then the old call is removed and the next decision calls you under unused numbers.',
        () async {
          final world = await CallWorld.start(builder, typesNotes: true);
          final atlas = await world.decisions.coordinatorOf('atlas');
          final harbor = await world.decisions.coordinatorOf('harbor');
          final oldDecision = await asksAndWaits(world, atlas, 'shell');
          final oldCall = (await Call.db.find(
            builder.build(),
            where: (t) => t.decisionId.equals(oldDecision),
          )).single;
          await world.stop();
          await world.decisions.decisions.forgetProject(
            world.decisions.projectOf(atlas),
          );
          await RowNumber.db.deleteWhere(
            builder.build(),
            where: (t) => t.name.inSet({
              Decision.t.tableName,
              Call.t.tableName,
            }),
          );

          await world.restart();
          await world.calls.settled;
          final next = await asksAndWaits(world, harbor, 'picker');
          final newCalls = await Call.db.find(
            builder.build(),
            where: (t) => t.chatId.equals(harbor.chatId),
          );

          expect(await calledBy(atlas), isEmpty);
          expect(next, greaterThan(oldDecision));
          expect(newCalls.map((row) => row.decisionId), [next]);
          expect(newCalls.single.id, greaterThan(oldCall.id!));
        },
      );

      test(
        'Given a decision opened by the version before, which counted no number for it, '
        'when the next is opened, '
        'then its number is past that one.',
        () async {
          final world = await DecisionWorld.start(builder);
          final caller = await world.coordinatorOf('atlas');
          final opened = await asks(world, caller, 'shell');
          await RowNumber.db.updateWhere(
            builder.build(),
            where: (t) => t.name.equals(Decision.t.tableName),
            columnValues: (t) => [t.last(opened - 1)],
          );

          final next = await asks(world, caller, 'picker');

          expect(next, greaterThan(opened));
        },
      );
    },
  );

  test(
    'Given the server\'s code, '
    'when its start is read, '
    'then it counts the numbers given before it tells where it listens, and before the calls start.',
    () {
      final start = File('lib/server.dart').readAsStringSync();
      final counted = start.indexOf('NumberedRows.hold');
      final told = start.indexOf('await _writePort(');
      final calls = start.indexOf('calls.start()');

      expect(
        (counted > 0, counted < told, counted < calls),
        (true, true, true),
      );
    },
  );

  test(
    'Given the server\'s code, '
    'when each insert into a table whose rows are named past their end is read, '
    'then none gives its rows their numbers but NumberedRows.',
    () {
      final classes = [
        for (final table in NumberedRows.names)
          [
            for (final word in table.split('_'))
              '${word[0].toUpperCase()}${word.substring(1)}',
          ].join(),
      ].join('|');
      final inserts = RegExp(
        '\\b(?:$classes)\\s*\\.db\\s*\\.(?:insert|upsert)\\w*'
        '|\\.db\\s*\\.(?:insert|upsert)\\w*<(?:$classes)>'
        '|INSERT INTO "?(?:${NumberedRows.names.join('|')})\\b',
      );
      final found = [
        for (final entry in Directory('lib').listSync(recursive: true))
          if (entry is File &&
              entry.path.endsWith('.dart') &&
              !entry.path.startsWith('lib/src/generated/'))
            for (final each in inserts.allMatches(entry.readAsStringSync()))
              '${entry.path}: ${each[0]}',
      ];

      expect(found, isEmpty);
    },
  );
}
