// S341's app probe: what the app's own code spends on a chat's history as
// its model comes (docs/probes/s341-chat-loading.md, run E): the window
// open on the chat, its history on its way, then the server's model, made
// up at the sizes the server probe measured. It times decoding the model
// off the wire and taking it into the app's model, then, in the app over a
// server that holds the model back, the frames from the model's arrival to
// the thread laying its history out under its face, the face gone, and
// the history risen in: each a count of frames 16 ms apart on the test's
// clock, and the wall time their pumps took in this debug build, the model
// made before it. Times and sizes only.
//
//   flutter test tool/probes/s341_model_take_probe.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../../test/support/app.dart';
import '../../test/support/fake_api.dart';
import '../../test/support/long_turn.dart' show retryFix;
import '../../test/support/motion.dart';
import '../../test/support/wire_fixtures.dart';

final _start = DateTime.utc(2026, 12, 5, 4);

/// [items] items, half your words and the agent's, half its calls, each
/// bubble [words] characters, every word made up.
List<wire.ChatItem> itemsOf(int items, {int words = 400}) {
  final text = List.filled(words ~/ 5, 'word').join(' ');
  return [
    for (var n = 0; n < items; n++)
      n.isEven
          ? wire.ChatItem(
              id: 'i$n',
              kind: n % 4 == 0
                  ? wire.ChatItemKind.userText
                  : wire.ChatItemKind.assistantText,
              text: text,
              truncated: false,
              running: false,
              queued: false,
              at: _start.add(Duration(seconds: n)),
            )
          : wire.ChatItem(
              id: 'c$n',
              kind: wire.ChatItemKind.toolCall,
              toolName: 'Bash',
              toolSummary: 'dart test part $n',
              toolCallId: 'k$n',
              truncated: false,
              running: false,
              queued: false,
              at: _start.add(Duration(seconds: n)),
            ),
  ];
}

/// A map of [count] stretches.
wire.ChatMap mapOf(int count) => wire.ChatMap(
  first: 0,
  stretches: [
    for (var n = 0; n < count; n++)
      wire.MapStretch(
        cursor: base64Encode(List.filled(110, n % 256)),
        from: _start.subtract(Duration(minutes: 10 * (count - n))),
        to: _start.subtract(Duration(minutes: 10 * (count - n) - 9)),
        messages: 4,
        runs: 3,
        lines: 1,
      ),
  ],
  days: [],
);

/// A model of [items] items and a map of [stretches].
wire.ChatModel modelOf({required int items, required int stretches}) =>
    wire.ChatModel(
      chatId: retryFix.value,
      turn: wire.ChatTurn(items: itemsOf(items), before: 'cursor'),
      decisions: [],
      pages: [],
      draft: wire.ChatDraft(text: '', at: _start, version: 0),
      map: mapOf(stretches),
      state: wire.ChatState(blocks: [], units: []),
      threads: [],
    );

void say(String line) {
  // ignore: avoid_print
  print('S341 app $line');
}

/// Decoding and taking [model], the median of 21.
void timeTake(String name, wire.ChatModel model) {
  final sent = jsonEncode(model);
  final decode = <int>[];
  final take = <int>[];
  for (var run = 0; run < 21; run++) {
    final watch = Stopwatch()..start();
    final read = wire.ChatModel.fromJson(
      jsonDecode(sent) as Map<String, dynamic>,
    );
    decode.add(watch.elapsedMicroseconds);
    watch.reset();
    chatModelOf(read);
    take.add(watch.elapsedMicroseconds);
  }
  decode.sort();
  take.sort();
  say(
    '$name kb=${sent.length ~/ 1024} '
    'decode=${decode[10] / 1000}ms take=${take[10] / 1000}ms',
  );
}

/// A server whose models' stream the probe drives alone: what the rows
/// tell reaches no model.
final class _HeldModels extends FakeApi {
  final held = StreamController<wire.ChatModelEvent>();

  @override
  Stream<wire.ChatModelEvent> watchModels(
    wire.ChatView? view, {
    bool cards = false,
    List<wire.HeldChat>? holds,
    int? shows,
  }) => held.stream;
}

/// The app open on Retry fix, its history on its way while the server
/// builds its model, then the model of [items] items and [stretches]
/// stretches: the frames, 16 ms apart, and their CPU time from its arrival
/// until the thread draws its history.
Future<void> timeDrawn(
  WidgetTester tester,
  String name, {
  required int items,
  required int stretches,
}) async {
  final api = _HeldModels();
  addTearDown(api.held.close);
  await pumpApp(tester, backend: ServerBackend(api));
  api.lists.last.add(
    wire.ChatListEvent(
      kind: wire.ChatListEventKind.snapshot,
      rows: [retryFixRow()],
    ),
  );
  await deliver(tester);
  openChat(tester, retryFix);
  await tester.pump();
  // Its face shows once half a second passed with nothing (loading.md).
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(motionLimit);
  final waiting = find.byType(OnItsWayFace).evaluate().isNotEmpty;
  final laidOut = find.descendant(
    of: find.byType(ThreadView),
    matching: find.textContaining('dart test part ${items - 1}'),
  );
  final face = find.byType(OnItsWayFace);
  final model = modelOf(items: items, stretches: stretches);
  const frame = Duration(milliseconds: 16);
  final watch = Stopwatch()..start();
  api.held
    ..add(
      wire.ChatModelEvent(
        kind: wire.ChatModelEventKind.listed,
        chatIds: [retryFix.value],
      ),
    )
    ..add(
      wire.ChatModelEvent(
        kind: wire.ChatModelEventKind.model,
        chatId: retryFix.value,
        model: model,
      ),
    );
  var frames = 0;
  while (laidOut.evaluate().isEmpty && frames < 100) {
    await tester.pump(frame);
    frames++;
  }
  final laidOutAt = (frames, watch.elapsedMilliseconds);
  // Laid out under the face, hidden until the face goes, then rising in
  // over the motion's long (thread_view.dart, risesBy).
  while (face.evaluate().isNotEmpty && frames < 200) {
    await tester.pump(frame);
    frames++;
  }
  final faceGoneAt = (frames, watch.elapsedMilliseconds);
  final rise = Motion.full.long.inMicroseconds ~/ frame.inMicroseconds + 1;
  for (var each = 0; each < rise; each++) {
    await tester.pump(frame);
    frames++;
  }
  say(
    '$name waited=$waiting '
    'laidOut=${laidOut.evaluate().isNotEmpty} '
    'laidOutAt=${laidOutAt.$1} frames ${laidOutAt.$2}ms '
    'faceGoneAt=${faceGoneAt.$1} frames ${faceGoneAt.$2}ms '
    'risenAt=$frames frames ${watch.elapsedMilliseconds}ms',
  );
}

void main() {
  test('times taking chat 26\'s and chat 5\'s sizes of model', () {
    timeTake('chat 26', modelOf(items: 114, stretches: 52));
    timeTake('chat 5', modelOf(items: 96, stretches: 1209));
  });

  testWidgets('warms the app\'s code up, chat 26\'s size once untimed', (
    tester,
  ) async {
    await timeDrawn(tester, 'warm-up', items: 114, stretches: 52);
  });

  testWidgets('times chat 26\'s size of model from its arrival to its '
      'history risen in', (tester) async {
    await timeDrawn(tester, 'chat 26', items: 114, stretches: 52);
  });

  testWidgets('times chat 5\'s size of model from its arrival to its '
      'history risen in', (tester) async {
    await timeDrawn(tester, 'chat 5', items: 96, stretches: 1209);
  });
}
