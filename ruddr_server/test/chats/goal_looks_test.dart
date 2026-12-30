import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:ruddr_server/src/chats/chat_goals.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/goal_book.dart' show GoalStand;
import 'package:test/test.dart';

/// The looks at the goals that go on in their agents' own store (S534; S868):
/// one for them all every two seconds, off the server's loop, each goal that
/// store changed read again, once.
void main() {
  /// When the goals were set, and when one changes since.
  final set = DateTime.utc(2026, 12, 28, 9);
  final changed = set.add(const Duration(minutes: 3));

  /// A goal of [state] that its agent's own store changed last at [at].
  GoalStand goal(ChatGoalState state, DateTime at) => (
    goal: ChatGoal(
      objective: 'The build is green',
      state: state,
      since: set,
      actions: const [],
    ),
    loop: null,
    heldAt: at,
    met: null,
  );

  group(
    'Given chats 1 and 2, whose goals go on in their agents\' store, as last read,',
    () {
      late Map<int, GoalStand> stands;
      late Map<int, DateTime> store;
      late List<int> read;
      late List<List<int>> looks;

      /// What the store answers a look with: what it holds, unless a test holds
      /// it back or has it fail.
      late Future<Map<int, DateTime>> Function() answers;
      late ChatGoals goals;

      /// Reads both goals, as [time] has it, and forgets those reads (mechanics
      /// only).
      void readsBoth(FakeAsync time) {
        unawaited(goals.readNow(1));
        unawaited(goals.readNow(2));
        time.flushMicrotasks();
        read.clear();
      }

      /// Has chat 2's goal stand [state] since [changed], in its store too.
      void changes(ChatGoalState state) {
        stands[2] = goal(state, changed);
        store[2] = changed;
      }

      setUp(() {
        stands = {
          1: goal(ChatGoalState.working, set),
          2: goal(ChatGoalState.working, set),
        };
        store = {1: set, 2: set};
        read = [];
        looks = [];
        answers = () async => {...store};
        goals = ChatGoals(
          read: (chatId) async {
            read.add(chatId);
            return stands[chatId]!;
          },
          heldAt: (chatIds) {
            looks.add([...chatIds]);
            return answers();
          },
          log: printOnFailure,
        );
      });

      test(
        'when two seconds pass, '
        'then one look asks of both.',
        () {
          fakeAsync((time) {
            readsBoth(time);
            time.elapse(const Duration(seconds: 2));
          });

          expect(looks, [
            [1, 2],
          ]);
        },
      );

      test(
        'when the store stops chat 2\'s over its budget, '
        'then two seconds later that one is read again, alone.',
        () {
          fakeAsync((time) {
            readsBoth(time);
            changes(ChatGoalState.overBudget);
            time.elapse(const Duration(seconds: 2));
          });

          expect(read, [2]);
        },
      );

      test(
        'when the store changes chat 2\'s and answers its look seven seconds late, '
        'then that one is read again once.',
        () {
          fakeAsync((time) {
            readsBoth(time);
            changes(ChatGoalState.working);
            final answer = Completer<Map<int, DateTime>>();
            answers = () => answer.future;
            time.elapse(const Duration(seconds: 9));
            answer.complete({...store});
            time.flushMicrotasks();
          });

          expect(read, [2]);
        },
      );

      test(
        'when a look fails, and the store changes chat 2\'s, '
        'then the next look has that one read again.',
        () {
          fakeAsync((time) {
            readsBoth(time);
            answers = () async => throw StateError('the store is being mended');
            time.elapse(const Duration(seconds: 2));
            changes(ChatGoalState.working);
            answers = () async => {...store};
            time.elapse(const Duration(seconds: 2));
          });

          expect(read, [2]);
        },
      );

      test(
        'when both are paused, '
        'then the store is looked at no more.',
        () {
          fakeAsync((time) {
            readsBoth(time);
            stands = {
              1: goal(ChatGoalState.paused, changed),
              2: goal(ChatGoalState.paused, changed),
            };
            readsBoth(time);
            time.elapse(const Duration(minutes: 1));
          });

          expect(looks, isEmpty);
        },
      );
    },
  );
}
