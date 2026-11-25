import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'launch_lost_answer_test.dart' show eventually;
import 'support/fake_terminals.dart';
import 'support/timer_gate.dart';

void main() {
  withServerpod('Launch adoption boundaries', (sessionBuilder, endpoints) {
    Future<Chat?> row(int id) => Chat.db.findById(sessionBuilder.build(), id);

    Future<FakeHcCore> core() async {
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      return core;
    }

    /// A chat kept as its launch was sent, before hc answered: Starting.
    Future<Chat> keptChat() => Chat.db.insertRow(
      sessionBuilder.build(),
      withState(
        Chat(
          agentKind: AgentKind.claude,
          cwd: '/scratch/kept-launch',
          createdAt: DateTime.utc(2026, 11, 7, 9),
        ),
        const AgentColumns(),
      ),
    );

    Map<String, Object?> terminal(Chat chat) => terminalRecord(
      't77',
      labels: {
        'app': 'ruddr',
        'ruddr.agent': 'claude',
        'ruddr.chat': '${chat.id}',
      },
      status: {'state': 'idle'},
    );

    group('Given a kept chat whose adoption write failed in SQLite,', () {
      late AgentService agents;
      late FakeHcCore hc;
      late Chat chat;
      late Chat afterFailure;

      setUpAll(() async {
        chat = await keptChat();
        hc = await core();
        hc.terminals = [terminal(chat)];
        await sessionBuilder.build().db.unsafeExecute('''
          CREATE TRIGGER reject_adoption
          BEFORE UPDATE OF "agentRecord" ON "chat"
          WHEN NEW.id = ${chat.id} AND NEW."agentRecord" LIKE '%"t77"%'
          BEGIN
            SELECT RAISE(FAIL, 'scratch storage failure');
          END;
        ''');
        addTearDown(
          () => sessionBuilder.build().db.unsafeExecute(
            'DROP TRIGGER IF EXISTS reject_adoption',
          ),
        );
        final failed = Completer<void>();
        agents = AgentService(
          gateway: HcGateway(
            socketPath: hc.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
          ),
          hooksDirectory: '/scratch/hooks',
          withSession: <T>(action) => action(sessionBuilder.build()),
          log: (message) {
            if (message.startsWith('could not keep chat ${chat.id}\'s ') &&
                !failed.isCompleted) {
              failed.complete();
            }
          },
        );
        addTearDown(agents.close);
        await agents.start();
        await failed.future.timeout(hangAfter);
        afterFailure = (await row(chat.id!))!;
      });

      group(
        'when storage recovers and hc reports the same live terminal again,',
        () {
          late Chat saved;
          late AgentView? agent;

          setUpAll(() async {
            await sessionBuilder.build().db.unsafeExecute(
              'DROP TRIGGER reject_adoption',
            );
            final resynced = next<HcResync>(agents.gateway);
            hc.push({
              'method': 'missed',
              'params': {'seq': ++hc.seq, 'terminals': hc.terminals},
            });
            await resynced;
            saved = (await eventually(
              () => row(chat.id!),
              (value) => value?.agentState.hcAddress == 't77',
            ))!;
            agent = agents.agentOf(chat.id!);
          });

          test(
            'then the terminal is eventually adopted in storage as well as the fleet.',
            () {
              expect(afterFailure.agentState.hcAddress, isNull);
              expect(agent?.id, 't77');
              expect(saved.agentState.hcAddress, 't77');
              expect(saved.agentState.endedAt, isNull);
            },
          );
        },
      );
    });

    group(
      'Given a launch whose reply and terminal never arrive while hc stays connected,',
      () {
        late AgentService agents;
        late ChatList list;
        late Directory folder;
        late TimerGate reply;
        late TimerGate appearance;
        late FakeHcCore hc;

        setUpAll(() async {
          hc = await core();
          final terminals = FakeTerminals(hc);
          final normal = hc.onCall;
          hc.onCall = (method, params) => method == 'terminal.run'
              ? FakeHcCore.noReply
              : normal(method, params);
          folder = await Directory.systemTemp.createTemp('launch-row.');
          addTearDown(() => folder.delete(recursive: true));
          reply = TimerGate(const Duration(hours: 1));
          appearance = TimerGate(const Duration(hours: 2));
          agents = AgentService(
            gateway: HcGateway(
              socketPath: terminals.core.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
            ),
            hooksDirectory: '/scratch/hooks',
            runTimeout: reply.delay,
            attentionAfter: appearance.delay,
            withSession: <T>(action) => action(sessionBuilder.build()),
          );
          await agents.start();
          addTearDown(agents.close);
          final transcripts = TranscriptService(
            gateway: agents.gateway,
            withSession: <T>(action) => action(sessionBuilder.build()),
            chatOf: agents.chat,
            addressOf: agents.addressOf,
          )..start();
          addTearDown(transcripts.close);
          list = ChatList(agents: agents, transcripts: transcripts)..start();
          addTearDown(list.close);
          await until(() => agents.gateway.connected);
        });

        group('when both waits expire without a reconnect,', () {
          late Chat saved;
          late List<ChatListRow> rows;

          setUpAll(() async {
            final pending = reply.run(
              () => appearance.run(() async {
                try {
                  await agents.launch(
                    LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
                  );
                } on AgentException {
                  // A lost answer is expected; the kept row still has to be visible.
                }
              }),
            );
            await until(
              () => hc.calls.any((call) => call.$1 == 'terminal.run'),
            );
            reply.fire();
            await pending;
            appearance.fire();
            final id = agents.chats.keys.reduce((a, b) => a > b ? a : b);
            // The list's row, as the tests read it: a chat's end shows only
            // once its row is written (SPEC §12.3), so the row can land
            // before the list hears of it.
            await until(
              () => list.rows.any(
                (value) => value.chatId == id && value.stopped != null,
              ),
            );
            saved = (await row(id))!;
            rows = List.of(list.rows);
          });

          test('then the retained stopped chat appears in the chat list.', () {
            expect(
              rows.where((value) => value.chatId == saved.id),
              hasLength(1),
            );
          });

          test(
            'then the retained chat reports that its agent stopped.',
            () {
              expect(
                rows
                    .where((value) => value.chatId == saved.id)
                    .firstOrNull
                    ?.stopped,
                isNotNull,
              );
            },
          );
        });
      },
    );

    group(
      'Given a launch in flight while the mirror receives an empty snapshot,',
      () {
        late AgentService agents;
        late FakeHcCore hc;
        late Directory folder;
        late Completer<Object?> answer;
        late Future<AgentView> launching;
        late Chat chat;

        setUpAll(() async {
          hc = await core();
          FakeTerminals(hc);
          answer = Completer<Object?>();
          hc.onCall = (method, params) => method == 'terminal.run'
              ? answer.future
              : throw FakeHcError('unknown_method', method);
          agents = AgentService(
            gateway: HcGateway(
              socketPath: hc.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
            ),
            hooksDirectory: '/scratch/hooks',
            withSession: <T>(action) => action(sessionBuilder.build()),
          );
          await agents.start();
          addTearDown(agents.close);
          addTearDown(() {
            if (!answer.isCompleted) answer.complete(FakeHcCore.noReply);
          });
          await until(() => agents.gateway.connected);
          folder = await Directory.systemTemp.createTemp('in-flight.');
          addTearDown(() => folder.delete(recursive: true));
          launching = agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
          );
          await until(() => hc.calls.any((call) => call.$1 == 'terminal.run'));
          chat = agents.chats.values.reduce((a, b) => a.id! > b.id! ? a : b);
          final resynced = next<HcResync>(agents.gateway);
          hc.push({
            'method': 'missed',
            'params': {'seq': ++hc.seq, 'terminals': []},
          });
          await resynced;
        });

        group(
          'when hc subsequently reports the terminal and answers the launch,',
          () {
            late Chat before;
            late Chat after;
            late AgentView launched;

            setUpAll(() async {
              before = (await row(chat.id!))!;
              final record = terminal(chat);
              hc.terminals = [record];
              hc.push(event(++hc.seq, 'created', 't77', record));
              answer.complete(record);
              launched = await launching;
              after = (await row(chat.id!))!;
            });

            test(
              'then the in-flight chat was not ended by the earlier snapshot.',
              () {
                expect(before.agentState.endedAt, isNull);
              },
            );

            test(
              'then the successful launch keeps its original live chat.',
              () {
                expect(
                  (
                    launched.chatId,
                    after.id,
                    after.agentState.hcAddress,
                    after.agentState.endedAt,
                  ),
                  (chat.id, chat.id, 't77', null),
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
