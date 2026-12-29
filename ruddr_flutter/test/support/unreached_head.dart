import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import 'app.dart' show deliver;
import 'motion.dart';

/// The head of [screen], a phone's.
Finder headOf(Finder screen) =>
    find.descendant(of: screen, matching: find.byType(ScreenHead));

/// The line in [head] that says the server can't be reached.
Finder unreachedIn(Finder head) =>
    find.descendant(of: head, matching: find.byType(UnreachedLine));

/// What [head] says is wrong, whole, cut or not; empty for nothing.
String saidIn(WidgetTester tester, Finder head) => tester
    .widgetList<RichText>(
      find.descendant(
        of: find.descendant(
          of: find.descendant(of: head, matching: find.byType(PhoneHeadWords)),
          matching: find.byType(Text),
        ),
        matching: find.byType(RichText),
      ),
    )
    .map((text) => text.text.toPlainText())
    .join(' | ');

/// The ground [head] paints under all it holds; null for none.
Color? groundOf(WidgetTester tester, Finder head) {
  final box = tester.widget<DecoratedBox>(
    find.descendant(of: head, matching: find.byType(DecoratedBox)).first,
  );
  return (box.decoration as BoxDecoration).color;
}

/// Where [head] and its ← stand.
({Rect head, Rect back}) placesOf(WidgetTester tester, Finder head) => (
  head: tester.getRect(head),
  back: tester.getRect(
    find.descendant(
      of: head,
      matching: find.byWidgetPredicate(
        (widget) => widget is IconButtonGhost && widget.label == 'Back',
      ),
    ),
  ),
);

/// The server of [backend] is lost, trying again [after] a wait, and what
/// that moves comes to rest.
Future<void> serverGoes(
  WidgetTester tester,
  FakeBackend backend, {
  required Duration after,
}) async {
  backend.loseServer(after: after);
  await deliver(tester);
  await tester.pump(motionLimit);
}

/// The server of [backend] answers again, and what that moves comes to rest.
Future<void> serverComesBack(WidgetTester tester, FakeBackend backend) async {
  backend.reachServer();
  await deliver(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}
