import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';

// A message box keeps the same room above its words as below them on every
// desktop, Windows' included, whose Material pieces stand closer by default:
// its room is the app's own (the owner, 2026-12-16: "The bottom part seems
// smaller than the top"; L432). Both draw the app on Windows from their
// start, as its theme is built once in a run.

void main() {
  testWidgets('Given P8 in the side panel on the Windows desktop, '
      'when its box takes the caret, '
      'then its line has as much room above it as below it (L432).', (
    tester,
  ) async {
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    await tester.tap(decisionWords);
    await settle(tester);

    final box = tester.getRect(inFoot(find.byType(MessageBox)));
    final line = tester.getRect(decisionWords);
    expect(line.top - box.top, box.bottom - line.bottom);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('Given Search open on the Windows desktop, '
      'when its box takes the caret, '
      'then the room above its words is the room below Send (L432).', (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await showChat(tester, ChatState.search.id);

    await tester.tap(composerField);
    await settle(tester);

    final box = tester.getRect(
      find.descendant(
        of: find.byType(Composer),
        matching: find.byType(MessageBox),
      ),
    );
    final words = tester.getRect(composerField);
    final send = tester.getRect(
      find.descendant(
        of: find.byType(Composer),
        matching: find.byType(SendButton),
      ),
    );
    expect(words.top - box.top, box.bottom - send.bottom);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
