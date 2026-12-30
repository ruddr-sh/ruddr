import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart' show ToastFrame;

import 'app.dart' show drawingClock;
import 'chat_menu.dart' show inMenuToast, menuToast;
import 'fixtures.dart';
import 'machine.dart';
import 'machine_fixtures.dart';
import 'pair_with_pc.dart' show studioKept;
import 'unreached_head.dart' show saidIn;

// The phone's sheets, questions and menus as what opened them goes, as Home's
// foot does while the PC can't be reached (A570; loading.md, *Out of reach*):
// they stand until you close them.

/// A phone paired with Studio-PC, whose machine reads as [machine], its time
/// the one the machine's figures were read at.
FakeBackend pairedWithStudio(Machine machine) => FakeBackend(
  chats: ChatState.atRest,
  machine: machine.copyWith(name: 'Studio-PC'),
  clock: drawingClock(MachinePage.readAt),
)..pairedPc.value = studioKept;

/// What [sheet] says of the PC under its title; empty while it's reached.
String unreachedOn(WidgetTester tester, Finder sheet) => saidIn(tester, sheet);

/// Whether Home's foot says the PC can't be reached, in its figures' place.
bool footUnreached() =>
    onFoot(find.byType(UnreachedFoot)).evaluate().isNotEmpty;

/// Whether Home is what a tap reaches, with nothing over it.
bool homeAlone() => find.byType(Home).hitTestable().evaluate().isNotEmpty;

/// The words of the app's toast that shows; none for none.
List<String> toastWords(WidgetTester tester) => [
  if (menuToast.evaluate().isNotEmpty)
    for (final text in tester.widgetList<RichText>(
      inMenuToast(find.byType(RichText)),
    ))
      if (text.text.toPlainText() case final words when words.isNotEmpty) words,
];

/// Whether the toast that shows is what a tap in its middle reaches, with no
/// sheet over it: its frame, as its words can end before its middle.
bool toastInFront() => find
    .ancestor(of: menuToast, matching: find.byType(ToastFrame))
    .hitTestable()
    .evaluate()
    .isNotEmpty;
