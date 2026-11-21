import 'dart:async';

import 'package:ruddr_server/src/chats/chat_warming.dart';
import 'package:ruddr_server/src/timing/call_timing.dart';
import 'package:test/test.dart';

/// The warming's pace (S155; ChatWarming.spare): the server's spare time,
/// which never comes while a call of yours works.
void main() {
  group('Given a call of yours working,', () {
    late CallTiming call;

    setUp(() {
      call = CallTiming()..begin();
      addTearDown(call.end);
    });

    test(
      'when the warming asks for the server\'s spare time, then it gets it only once your call ended.',
      () async {
        var given = false;
        unawaited(ChatWarming.spare().then((_) => given = true));
        await pumpEventQueue();
        final whileWorking = given;

        call.end();
        await pumpEventQueue();

        expect((whileWorking, given), (false, true));
      },
    );
  });
}
