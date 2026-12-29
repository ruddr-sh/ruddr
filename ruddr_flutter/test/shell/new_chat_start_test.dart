import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/pause.dart' show WaitLine;
import 'package:ruddr_flutter/src/shell/rail_choices.dart';

import '../support/app.dart';
import '../support/chat_filter.dart' show KeptRailChoices, showDesktopKept;
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/new_chat_start.dart';
import '../support/phone.dart';

// A new chat's first message and its row stand in their places from the
// frame you send it (L602): the message in the thread's own column, over
// the line it waits by, and its row where you made it, through its agent's
// start.

/// The names of the list's rows from its top, the new chat's as New chat.
List<String> rowsFromTop(WidgetTester tester) {
  final rows = [
    for (final row in tester.widgetList<ChatRow>(find.byType(ChatRow)))
      (tester.getTopLeft(find.byWidget(row)).dy, row.chat.name),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, name) in rows) name];
}

/// Where the message stands in [view], from its left and its foot, the one
/// drawn of it there.
Offset placeIn(WidgetTester tester, Type view) => tester.getBottomRight(
  find.descendant(
    of: find.byType(view),
    matching: find.text(words, findRichText: true),
  ),
);

/// Those of [places] a screen's pixel or more from the last of them.
List<Offset> moved(List<Offset> places) => [
  for (final place in places)
    if ((place - places.last).distance >= 1) place,
];

/// What stands under the message.
String lineUnder(WidgetTester tester) => tester
    .widget<RichText>(
      find
          .descendant(
            of: find.byType(WaitLine),
            matching: find.byType(RichText),
          )
          .first,
    )
    .text
    .toPlainText(includePlaceholders: false);

void main() {
  testWidgets('Given a new chat on the desktop, the server holding its start, '
      'when its first message is sent, its agent starts, and it comes up with the message still waiting, '
      'then the message stands in one place in every frame.', (tester) async {
    final backend = FakeBackend(chats: chatsWith(atWork: {}))
      ..launchesAtRest = true;
    final held = holdLaunches(backend);
    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await sendFromNewChat(tester);

    Offset place() => placeIn(tester, ChatArea);
    final places = [place(), ...await eachFrame(tester, motionLimit, place)];
    held.complete();
    places.addAll(await eachFrame(tester, motionLimit, place));
    final started = startedOn(backend).id;
    await changeChat(
      tester,
      backend,
      started,
      (chat) => chat.copyWith(agentId: 'started', word: 'idle'),
    );
    places.addAll(await eachFrame(tester, motionLimit, place));

    expect(moved(places), isEmpty);
  });

  testWidgets(
    'Given a new chat on the desktop, the server holding its start, '
    'when its first message is sent, its agent starts, and it comes up with the message still waiting, '
    'then the message says Queued at once, Cancel once the server holds it, and then that it waits to go in.',
    (tester) async {
      final backend = FakeBackend(chats: chatsWith(atWork: {}))
        ..launchesAtRest = true;
      final held = holdLaunches(backend);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await sendFromNewChat(tester);

      final lines = [lineUnder(tester)];
      held.complete();
      await deliver(tester);
      await settle(tester);
      lines.add(lineUnder(tester));
      await changeChat(
        tester,
        backend,
        startedOn(backend).id,
        (chat) => chat.copyWith(agentId: 'started', word: 'idle'),
      );
      lines.add(lineUnder(tester));

      expect(lines, ['Queued', 'Queued · ', 'Waiting to be sent · ']);
    },
  );

  testWidgets(
    'Given a new chat on the phone 360 wide, the server holding its start, '
    'when its first message is sent and its agent starts, '
    'then the message stands in one place in every frame.',
    (tester) async {
      final backend = FakeBackend(chats: chatsWith(atWork: {}))
        ..launchesAtRest = true;
      final held = holdLaunches(backend);
      setWindowSize(tester, narrowPhone);
      await pumpApp(tester, backend: backend);
      await chooseNewChat(tester);
      await settle(tester);
      await sendOnPhone(tester);

      Offset place() => placeIn(tester, ChatScreen);
      final places = [place(), ...await eachFrame(tester, motionLimit, place)];
      held.complete();
      places.addAll(await eachFrame(tester, motionLimit, place));

      expect(startedOn(backend).id, isNotNull);
      expect(moved(places), isEmpty);
    },
  );

  testWidgets(
    'Given a new chat on the phone 360 wide, its first message sent, '
    'when its agent starts, '
    "then its project chip's row folds away, the thread gliding up into its room.",
    (tester) async {
      final backend = FakeBackend(chats: chatsWith(atWork: {}))
        ..launchesAtRest = true;
      final held = holdLaunches(backend);
      setWindowSize(tester, narrowPhone);
      await pumpApp(tester, backend: backend);
      await chooseNewChat(tester);
      await settle(tester);
      await sendOnPhone(tester);
      await settle(tester);
      double top() => tester.getTopLeft(find.byType(ChatBody)).dy;
      final before = top();

      held.complete();
      await deliver(tester);
      final tops = await eachFrame(tester, motionLimit, top);

      expect(tops.last, lessThan(before));
      expect([before, ...tops], contains(inExclusiveRange(tops.last, before)));
    },
  );

  testWidgets('Given Retry fix at work, and a new chat opened from Search, '
      "when its first message is sent and its agent starts, "
      'then its row stands on top in every frame, the message its line.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: chatsWith(atWork: {'Retry fix'}))
      ..launchesAtRest = true;
    final held = holdLaunches(backend);
    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await sendFromNewChat(tester);

    (String, String) top() =>
        (rowsFromTop(tester).first, rowReads(tester, 'New chat').line);
    final tops = [top(), ...await eachFrame(tester, motionLimit, top)];
    held.complete();
    tops.addAll(await eachFrame(tester, motionLimit * 2, top));

    expect(startedOn(backend).atWork, isFalse);
    expect(tops, everyElement(('New chat', words)));
  });

  testWidgets(
    'Given Retry fix and Design pages at work, and a new chat opened from Search, '
    "when its first message is sent and its agent starts, "
    'then its row stands on top in every frame.',
    (tester) async {
      final backend = FakeBackend(
        chats: chatsWith(atWork: {'Retry fix', 'Design pages'}),
      )..launchesAtRest = true;
      final held = holdLaunches(backend);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await sendFromNewChat(tester);

      String top() => rowsFromTop(tester).first;
      final tops = [top(), ...await eachFrame(tester, motionLimit, top)];
      held.complete();
      tops.addAll(await eachFrame(tester, motionLimit * 2, top));

      expect(startedOn(backend).atWork, isFalse);
      expect(tops, everyElement('New chat'));
    },
  );

  testWidgets(
    'Given the list grouped by project, Retry fix at work in another, and a new chat opened from Search, '
    "when its first message is sent and its agent starts, "
    'then its row stands on top in every frame.',
    (tester) async {
      final backend = FakeBackend(chats: chatsWith(atWork: {'Retry fix'}))
        ..launchesAtRest = true;
      final held = holdLaunches(backend);
      final kept = KeptRailChoices();
      await kept.write(const RailChoices(grouped: true));
      await showDesktopKept(tester, backend, kept);
      await sendFromNewChat(tester);

      String top() => rowsFromTop(tester).first;
      final tops = [top(), ...await eachFrame(tester, motionLimit, top)];
      held.complete();
      tops.addAll(await eachFrame(tester, motionLimit * 2, top));

      expect(startedOn(backend).atWork, isFalse);
      expect(tops, everyElement('New chat'));
    },
  );

  testWidgets(
    'Given the desktop listing Focus, Retry fix at work, and a new chat opened from Search, '
    "when its first message is sent and its agent starts, "
    'then its row leads Working and new.',
    (tester) async {
      final backend = FakeBackend(chats: chatsWith(atWork: {'Retry fix'}))
        ..launchesAtRest = true;
      final held = holdLaunches(backend);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await lookThrough(tester, 'Focus');
      await sendFromNewChat(tester);

      held.complete();
      await deliver(tester);
      await settle(tester);

      final lines = focusLines(tester);
      expect(startedOn(backend).atWork, isFalse);
      expect(lines[lines.indexOf('Working and new') + 1], 'New chat');
    },
  );

  testWidgets(
    'Given Retry fix at work, and a new chat whose agent started, its row on top, '
    'when you leave it for Search before its agent takes the message, '
    'then its row takes its own place, under the chat at work and over those at rest.',
    (tester) async {
      final backend = FakeBackend(chats: chatsWith(atWork: {'Retry fix'}))
        ..launchesAtRest = true;
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await sendFromNewChat(tester);
      await deliver(tester);
      await settle(tester);
      final open = rowsFromTop(tester).first;

      await showChat(tester, ChatState.search.id);
      await settle(tester);

      expect(
        [open, ...rowsFromTop(tester).take(2)],
        ['New chat', 'Retry fix', 'New chat'],
      );
    },
  );

  testWidgets(
    'Given Retry fix at work, and a new chat left for Search before its agent took the message, '
    'when its agent takes it, '
    'then its row leads the chats at work.',
    (tester) async {
      final backend = FakeBackend(chats: chatsWith(atWork: {'Retry fix'}))
        ..launchesAtRest = true;
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await sendFromNewChat(tester);
      await deliver(tester);
      await showChat(tester, ChatState.search.id);
      await settle(tester);

      await changeChat(
        tester,
        backend,
        startedOn(backend).id,
        (chat) => chat.copyWith(
          state: AgentState.working,
          machineAtWork: true,
          machineTurnOpen: true,
        ),
      );
      await settle(tester);

      expect(rowsFromTop(tester).take(2), ['New chat', 'Retry fix']);
    },
  );

  testWidgets(
    'Given Retry fix at work, and a new chat whose first message is on its way, '
    'when the server refuses its start, '
    'then its row still stands on top, and the message is back in its box alone.',
    (tester) async {
      final backend = FakeBackend(chats: chatsWith(atWork: {'Retry fix'}))
        ..launchRefusal = 'no room for another agent';
      final held = holdLaunches(backend);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await sendFromNewChat(tester);

      held.complete();
      await deliver(tester);
      await settle(tester);

      expect(rowsFromTop(tester).first, 'New chat');
      expect(tester.widget<EditableText>(composerField).controller.text, words);
      expect(find.byType(WaitLine), findsNothing);
    },
  );
}
