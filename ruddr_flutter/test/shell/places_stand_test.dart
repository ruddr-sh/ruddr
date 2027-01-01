import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show WindowBody;

import '../support/app.dart';
import '../support/captures.dart' show PaintedWindow, windowAsItStands;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/opens_in_turn.dart';
import '../support/pages.dart' show goThrough;
import 'opens_in_turn_test.dart' show seenOf, startInTurn;
import 'opens_where_left_test.dart' show releaseNotes, repliesOf;
import 'warm_chat_test.dart' show rowOf, threadInSight;

// What you leave stands as it stood, the panel beside it too, until the chat that
// comes is whole (A811; motion.md, *Opening a chat*): no blank panel, and no pane laid
// out for another's room. The window's pixels are read under the heads, which name
// the chat you pressed from the press's own frame, and beside the rail, whose rows
// say which is chosen.

/// Release notes and Search, thirty replies long each, with ten decisions of Release
/// notes' waiting, among the chats of the shell's page.
FakeBackend _backend() => FakeBackend(
  chats: [...ChatState.chats, releaseNotes],
  projects: Projects.all,
  threads: {releaseNotes.id: repliesOf(30), ChatState.search.id: repliesOf(30)},
  decisions: questionsOf(releaseNotes.id, 10),
);

/// The window beside the rail, under the heads and over the message box.
Rect _under(WidgetTester tester, Rect chat) => Rect.fromLTRB(
  chat.left,
  WindowBody.panelHead * 1.5,
  tester.view.physicalSize.width / tester.view.devicePixelRatio,
  chat.bottom,
);

/// How many of [area]'s pixels differ between [one] and [other].
int _apart(PaintedWindow one, PaintedWindow other, Rect area) {
  final (was, now) = (one.within(area), other.within(area));
  var apart = 0;
  for (var at = 0; at < was.length; at++) {
    if (was[at] != now[at]) apart++;
  }
  return apart;
}

/// Clicks [chat]'s row, and reads how many pixels under the heads differ from how
/// [left] stood before, in each frame until [chat] is seen.
Future<List<int>> _apartUntil(
  WidgetTester tester,
  ChatId chat, {
  required ChatId left,
}) async {
  final area = _under(tester, tester.getRect(threadInSight(left)));
  final stood = await windowAsItStands(tester);
  await tester.tap(rowOf(chat));
  await tester.pump();
  final apart = <int>[];
  while (seenOf(tester, chat) == 0) {
    apart.add(_apart(stood, await windowAsItStands(tester), area));
    await tester.pump(const Duration(milliseconds: 16));
  }
  return apart;
}

void main() {
  group('Given Release notes, its decisions beside it, left long ago,', () {
    late FakeBackend backend;

    setUp(() => backend = _backend());

    testWidgets(
      'when its row is clicked from Search, which has nothing beside it, '
      'then Search stands as it stood in each frame before Release notes shows.',
      (tester) async {
        await startInTurn(tester, backend);
        await showChat(tester, releaseNotes.id);
        await settle(tester);
        await goThrough(tester, PanelKind.decisions);
        await openSevenChats(tester);

        final apart = await _apartUntil(
          tester,
          releaseNotes.id,
          left: ChatState.search.id,
        );

        expect(apart, isNotEmpty);
        expect(apart, everyElement(0));
      },
    );
  });

  group('Given Release notes open, its decisions beside it,', () {
    late FakeBackend backend;

    setUp(() => backend = _backend());

    testWidgets(
      'when the row of Retry fix, never opened, is clicked, '
      'then Release notes and its decisions stand as they stood in each frame before Retry fix shows.',
      (tester) async {
        await startInTurn(tester, backend);
        await showChat(tester, releaseNotes.id);
        await settle(tester);
        await goThrough(tester, PanelKind.decisions);
        await settle(tester);

        final apart = await _apartUntil(
          tester,
          ChatState.retryFix.id,
          left: releaseNotes.id,
        );

        expect(apart, isNotEmpty);
        expect(apart, everyElement(0));
      },
    );
  });
}
