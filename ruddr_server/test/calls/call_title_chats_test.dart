import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:serverpod/serverpod.dart' show SerializationManager;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';
import '../support/sessions.dart';

/// A call's view names the chats its title numbers (S376): the phone's
/// push, behind the app, has no list of chats, so the view carries each
/// listed chat's name by the number its title writes, as `chat 26`, as
/// the rail names it, a member by its name in its team, and one with no
/// name yet by none, which the app names as its rail does. Each view is
/// read as the wire carries it, through its JSON.
void main() {
  /// [view] as the app reads it, through the JSON the wire carries
  /// (mechanics only).
  CallView? overTheWire(CallView? view) => Protocol().deserialize<CallView?>(
    jsonDecode(SerializationManager.encodeForProtocol(view)),
  );

  withServerpod('The chats a call names', (sessionBuilder, endpoints) {
    group(
      'Given a coordinator in "app" named "Window", and a coordinator in "sync" named "Sync",',
      () {
        late CallWorld world;
        late Teammate caller;
        late Teammate sync;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          RuddrServices.calls = world.calls;
          addTearDown(() => RuddrServices.calls = null);
          caller = await world.decisions.coordinatorOf('app');
          sync = await world.decisions.coordinatorOf('sync');
          await world.statusOf(caller.agent, 'working');
          await world.chats.agents.rename(caller.chatId, 'Window');
          await world.chats.agents.rename(sync.chatId, 'Sync');
          await until(
            () =>
                world.chats.list.rowOf(caller.chatId)?.name == 'Window' &&
                world.chats.list.rowOf(sync.chatId)?.name == 'Sync',
          );
        });

        /// Opens a decision of [caller] it waits for, asking [question],
        /// ends its turn, and reads its call as the phone does (mechanics
        /// only).
        Future<CallView?> readAsking(String question) async {
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# $question\n## A. Beside the chat',
          );
          await world.endTurnOf(caller.agent);
          await world.made();
          return overTheWire(
            await endpoints.calls.read(
              asOwner(sessionBuilder),
              caller.chatId,
              CallType.decision,
              (await world.decisions.rowsOf(caller)).single.id,
              null,
            ),
          );
        }

        test(
          "when its agent opens a decision it waits for, its question naming Sync's chat by its number, and the phone reads its call, "
          'then the call names Sync by its number.',
          () async {
            final read = await readAsking(
              'Move the window as chat ${sync.chatId} did?',
            );

            expect(read?.titleChats, {sync.chatId: 'Sync'});
          },
        );

        test(
          'when its agent opens a decision it waits for, "Move the window 900000 pixels?", a number no chat has, '
          'and the phone reads its call, '
          'then the call names no chat.',
          () async {
            final read = await readAsking('Move the window 900000 pixels?');

            expect(
              (read?.title, read?.titleChats),
              ('Move the window 900000 pixels?', null),
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in "app", and another chat you titled "Wire audit", then cleared its name of, listed with no name,',
      () {
        late CallWorld world;
        late Teammate caller;
        late AgentView other;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          RuddrServices.calls = world.calls;
          addTearDown(() => RuddrServices.calls = null);
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          other = await world.launch(status: 'idle');
          await world.chats.agents.rename(other.chatId, 'Wire audit');
          await until(
            () => world.chats.list.rowOf(other.chatId)?.name == 'Wire audit',
          );
          await world.chats.agents.rename(other.chatId, null);
          await until(
            () => switch (world.chats.list.rowOf(other.chatId)) {
              ChatListRow(name: null, memberName: null) => true,
              _ => false,
            },
          );
        });

        test(
          "when the coordinator opens a decision it waits for, its question naming that chat by its number, and the phone reads its call, "
          'then the call lists that chat by its number with no name, for the app to name it as its rail does.',
          () async {
            await world.decisions.decisions.open(
              caller.token,
              topic: 'wire',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Check with chat ${other.chatId}?\n## A. Use it',
            );
            await world.endTurnOf(caller.agent);
            await world.made();

            final read = overTheWire(
              await endpoints.calls.read(
                asOwner(sessionBuilder),
                caller.chatId,
                CallType.decision,
                (await world.decisions.rowsOf(caller)).single.id,
                null,
              ),
            );

            expect(read?.titleChats, {other.chatId: null});
          },
        );
      },
    );

    group(
      'Given a coordinator in "app" and its member "reviewer", whose chat you titled "Wire audit",',
      () {
        late CallWorld world;
        late Teammate caller;
        late Teammate reviewer;

        setUp(() async {
          world = await CallWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
          );
          RuddrServices.calls = world.calls;
          addTearDown(() => RuddrServices.calls = null);
          caller = await world.decisions.coordinatorOf('app');
          reviewer = await startIn(world.chats, caller, 'reviewer');
          await world.statusOf(caller.agent, 'working');
          await world.chats.agents.rename(reviewer.chatId, 'Wire audit');
          await until(() {
            final row = world.chats.list.rowOf(reviewer.chatId);
            return row?.name == 'Wire audit' && row?.memberName == 'reviewer';
          });
        });

        test(
          "when the coordinator opens a decision it waits for, its question naming the reviewer's chat by its number, and the phone reads its call, "
          'then the call names that chat "reviewer", as the rail does.',
          () async {
            await world.decisions.decisions.open(
              caller.token,
              topic: 'wire',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Ask chat ${reviewer.chatId} to verify?\n## A. Ask',
            );
            await world.endTurnOf(caller.agent);
            await world.made();

            final read = overTheWire(
              await endpoints.calls.read(
                asOwner(sessionBuilder),
                caller.chatId,
                CallType.decision,
                (await world.decisions.rowsOf(caller)).single.id,
                null,
              ),
            );

            expect(read?.titleChats, {reviewer.chatId: 'reviewer'});
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
