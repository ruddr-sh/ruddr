import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';

import '../support/calls.dart';

void main() {
  group("Given each kind's call, as the shell page's Calls names them,", () {
    test('when a decision with options calls, '
        'then its kind reads Decision.', () {
      expect(CallsPage.searchDecision.kind, 'Decision');
    });

    test('when a check calls, '
        'then its kind reads Ready to check.', () {
      expect(CallsPage.screenCheck.kind, 'Ready to check');
    });

    test('when an Allow? calls, '
        'then its kind reads Allow?.', () {
      expect(CallsPage.retryPush.kind, 'Allow?');
    });

    test('when a finished turn calls, '
        'then its kind reads Finished.', () {
      expect(CallsPage.cadernosFinished.kind, 'Finished');
    });

    test('when a stopped agent calls, '
        'then its kind reads Stopped.', () {
      expect(kindOf(CallType.stopped), 'Stopped');
    });

    test('when a reply on a decision calls, '
        'then its kind reads Reply.', () {
      expect(kindOf(CallType.reply), 'Reply');
    });

    test("when a review's notes call, "
        'then its kind reads Review.', () {
      expect(kindOf(CallType.review), 'Review');
    });

    test("when the inbox's badge calls, "
        'then its kind reads GitHub.', () {
      expect(kindOf(CallType.github), 'GitHub');
    });
  });

  test("Given Observações's check, "
      'when its heading is read, '
      'then it names its chat and its kind.', () {
    expect(CallsPage.screenCheck.heading, 'Observações · Ready to check');
  });

  test("Given a check whose chat's name the server didn't read, "
      'when its heading is read, '
      'then it reads "New chat · Ready to check" (L670).', () {
    final call = Call(
      id: 41,
      item: CallsPage.screenCheck.item,
      at: CallsPage.at,
      avatarSeed: 'a2bu',
      decisionKind: DecisionKind.check,
    );

    expect(call.heading, 'New chat · Ready to check');
  });

  group("Given a push's data,", () {
    test("when it names Retry fix's Allow?, "
        'then its item is the Allow? on Retry fix, with no decision.', () {
      final item = CallItem.fromData({
        'type': 'approval',
        'chatId': '1',
        'approvalId': 'push',
      });

      expect(
        item,
        const CallItem(CallType.approval, ChatId(1), approval: 'push'),
      );
    });

    test("when it names a kind the app doesn't know, "
        'then it names no item.', () {
      final item = CallItem.fromData({'type': 'mention', 'chatId': '1'});

      expect(item, isNull);
    });

    test('when it names no chat, '
        'then it names no item.', () {
      final item = CallItem.fromData({'type': 'decision', 'decisionId': '31'});

      expect(item, isNull);
    });

    test('when it names an empty Allow? beside its decision, '
        'then its item has the decision and no Allow?.', () {
      final item = CallItem.fromData({
        'type': 'decision',
        'chatId': '4',
        'decisionId': '31',
        'approvalId': '',
      });

      expect(
        item,
        const CallItem(CallType.decision, ChatId(4), decision: DecisionId(31)),
      );
    });
  });

  test("Given Observações's check, "
      'when its item is written as a push carries it and read back, '
      'then it is the same item.', () {
    final item = CallsPage.screenCheck.item;

    final read = CallItem.fromData(item.data);

    expect(read, item);
  });
}
