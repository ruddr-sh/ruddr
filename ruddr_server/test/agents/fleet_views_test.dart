import 'package:ruddr_server/src/agents/fleet_views.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// The fleet keeps each chat's agents beside it (S789), in the order they
/// came, moved with each write of a terminal's view.
void main() {
  /// The agent on terminal [id], in chat [chat], in [folder].
  AgentView agent(String id, {required int chat, String folder = '/work'}) =>
      AgentView(
        id: id,
        chatId: chat,
        kind: AgentKind.claude,
        cwd: folder,
        live: true,
        pendingApprovals: const [],
      );

  group(
    'Given a fleet with terminals t1 and t3 in chat 1, and t2 in chat 2, which came in the order of their numbers,',
    () {
      late FleetViews fleet;

      /// The terminals of chats 1, 2 and 3.
      List<List<String>> chats() => [
        for (final chat in [1, 2, 3])
          [for (final view in fleet.ofChat(chat)) view.id],
      ];

      setUp(() {
        fleet = FleetViews()
          ..['t1'] = agent('t1', chat: 1)
          ..['t2'] = agent('t2', chat: 2)
          ..['t3'] = agent('t3', chat: 1);
      });

      test(
        'when each chat\'s agents are asked for, '
        'then chat 1\'s are t1 and t3, chat 2\'s is t2, and chat 3 has none.',
        () {
          final asked = chats();

          expect(asked, [
            ['t1', 't3'],
            ['t2'],
            <String>[],
          ]);
        },
      );

      test(
        'when t1 shows another folder, '
        'then chat 1\'s first is t1 as it shows now.',
        () {
          fleet['t1'] = agent('t1', chat: 1, folder: '/work/tide');

          expect(
            [for (final view in fleet.ofChat(1)) (view.id, view.cwd)],
            [('t1', '/work/tide'), ('t3', '/work')],
          );
        },
      );

      test(
        'when t1 moves to chat 2, '
        'then chat 2\'s are t1 and t2, in the order they came, and chat 1\'s is t3.',
        () {
          fleet['t1'] = agent('t1', chat: 2);

          expect(chats(), [
            ['t3'],
            ['t1', 't2'],
            <String>[],
          ]);
        },
      );

      test(
        'when t2 goes, and comes again in chat 1, '
        'then it\'s the last of chat 1\'s, and chat 2 has none.',
        () {
          fleet
            ..remove('t2')
            ..['t2'] = agent('t2', chat: 1);

          expect(chats(), [
            ['t1', 't3', 't2'],
            <String>[],
            <String>[],
          ]);
        },
      );

      test(
        'when hc tells its terminals anew, t3 alone, '
        'then chat 1\'s is t3, and chat 2 has none.',
        () {
          fleet
            ..clear()
            ..['t3'] = agent('t3', chat: 1);

          expect(chats(), [
            ['t3'],
            <String>[],
            <String>[],
          ]);
        },
      );
    },
  );
}
