import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// A copy of a chat's row that clears its subscription is on Main, however
/// many copies were made before (S754). Dart's own compiler, once it compiled
/// the copy again after so many, kept the number in place of the null:
/// tool/ci/server.sh says how, and starts its tests with a switch beside it,
/// as every script of tool/ci and the guard do. By hand:
///
///   dart --max-polymorphic-checks=1 test test/chats/copied_rows_test.dart
///
/// The switch can go once this passes without it, on the Dart our tests run
/// on.
///
/// The app's tests run on the same compiler, with no such switch. One that
/// meets it reads as this: a nullable `int`, `double` or `num` just set to
/// null still holds what it held, after enough tests before it, and the same
/// test passes by itself.
void main() {
  test(
    'Given a chat on subscription 1, its row copied 200,000 times, every other copy naming that subscription, '
    'when a copy names none, '
    'then it\'s on Main.',
    () {
      var chat = Chat(
        agentKind: AgentKind.claude,
        cwd: '/work/atlas',
        createdAt: DateTime.utc(2026, 12, 25),
        subscriptionId: 1,
      );
      for (var copies = 0; copies < 200000; copies++) {
        chat = copies.isEven
            ? chat.copyWith(subscriptionId: 1)
            : chat.copyWith();
      }

      final cleared = chat.copyWith(subscriptionId: null);

      expect(cleared.subscriptionId, isNull);
    },
  );
}
