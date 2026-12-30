import 'package:ruddr_server/src/calls/push_sender.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';

/// Every push leaves by one sender, a call's and the disk's (S894), which
/// keeps those that couldn't leave and sends them again (S834): one tried for
/// all while the way is gone, and all once it's back. What a call or the disk
/// decides of its own is their services' tests'; the phones and Google are
/// stand-ins here.
void main() {
  group(
    'Given the network away, the push of a stop, call 7, and that of your disk, call -5, unable to leave one after the other,',
    () {
      late FakeClock clock;
      late PushSender sender;
      late List<int> tried;
      late bool away;

      setUp(() async {
        clock = FakeClock(DateTime.utc(2026, 12, 25, 9));
        tried = [];
        away = true;
        sender = PushSender(
          push: (call, _, _, {day, but = const {}}) async {
            tried.add(call);
            return (reached: away ? const <int>[] : [3], owed: away);
          },
          timer: clock.timer,
        );
        addTearDown(sender.close);
        await _push(sender, 7, CallType.stopped);
        await _push(sender, -5, CallType.disk);
        tried.clear();
      });

      test(
        'when the network is back and 15 s pass, '
        'then both go once, the disk\'s first.',
        () async {
          away = false;
          await _passes(sender, clock, const Duration(seconds: 15));

          expect(tried, [-5, 7]);
        },
      );

      test(
        'when 15 s pass with the network still away, '
        'then the disk\'s alone is tried, for both.',
        () async {
          await _passes(sender, clock, const Duration(seconds: 15));

          expect(tried, [-5]);
        },
      );

      test(
        'when the network is back and another stop\'s push, call 8, leaves before the 15 s, '
        'then both follow it.',
        () async {
          away = false;
          await _push(sender, 8, CallType.stopped);
          await _passes(sender, clock, Duration.zero);

          expect(tried, [8, -5, 7]);
        },
      );

      test(
        'when the server stops, the network is back and a minute passes, '
        'then neither goes.',
        () async {
          sender.close();
          away = false;
          await _passes(sender, clock, const Duration(minutes: 1));

          expect(tried, isEmpty);
        },
      );
    },
  );

  test(
    'Given the network away, the push of a stop, call 7, unable to leave, and that of your disk, call -5, which has room again since, '
    'when the network is back and 15 s pass, '
    'then the stop\'s goes alone.',
    () async {
      final clock = FakeClock(DateTime.utc(2026, 12, 25, 9));
      final went = <int>[];
      var away = true;
      final sender = PushSender(
        push: (call, _, _, {day, but = const {}}) async {
          if (!away) went.add(call);
          return (reached: away ? const <int>[] : [3], owed: away);
        },
        timer: clock.timer,
      );
      addTearDown(sender.close);
      await _push(sender, 7, CallType.stopped);
      await _push(sender, -5, CallType.disk, stillGoes: false);

      away = false;
      await _passes(sender, clock, const Duration(seconds: 15));

      expect(went, [7]);
    },
  );
}

/// Pushes call [call], of [type], by [sender], and again as its turn comes
/// while it [stillGoes].
Future<void> _push(
  PushSender sender,
  int call,
  CallType type, {
  bool stillGoes = true,
}) => sender.push(
  call,
  (
    type: type,
    chatId: null,
    decisionId: null,
    approvalId: null,
    threadId: null,
  ),
  null,
  again: () async {
    if (stillGoes) await _push(sender, call, type);
    return stillGoes;
  },
);

/// Has [by] pass on [clock], and what [sender] sends then go.
Future<void> _passes(PushSender sender, FakeClock clock, Duration by) async {
  clock.moveTo(clock.now().add(by));
  await sender.settled;
}
