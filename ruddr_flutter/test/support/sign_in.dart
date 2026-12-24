import 'dart:async';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/shell/account.dart';
import 'package:ruddr_flutter/src/shell/call_toast.dart' show CallToastLayer;
import 'package:ruddr_flutter/src/shell/plan.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart';

import 'app.dart' show findGlyph;
import 'descendant.dart';
import 'motion.dart';

// The R at the bar's right end, signed in or out (go-to-market/p1 A;
// design page 79), its menu, and your plan's toasts.

/// The R at the bar's right end, by its tip.
final theR = find.byWidgetPredicate(
  (widget) => widget is Tip && widget.tip == 'Ruddr: your plan',
);

/// The R's menu, risen from it.
final accountMenu = find.byType(AccountMenu);

/// What [finder] finds in the R's menu.
Finder inAccountMenu(Finder finder) =>
    descendant(of: accountMenu, matching: finder);

/// The words the R's menu shows, in order: its head, the plan's lines, and
/// each item's words.
List<String> accountMenuWords(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(inAccountMenu(find.byType(Text))))
    ?text.data,
];

/// The offer of Anywhere in the R's menu (A438; design page 110).
final offerCard = inAccountMenu(find.byType(OfferCard));

/// The button in the R's menu that reads [label], as the offer's Start 7
/// days free.
Finder offerButton(String label) =>
    inAccountMenu(find.widgetWithText(Button, label));

/// The colour of the R's dot.
Color? theRDotOf(WidgetTester tester) => tester
    .widget<Glyph>(find.descendant(of: theR, matching: findGlyph(Glyphs.mark)))
    .accent;

/// Where a call's toast stands, and your plan's.
final toastPlace = find.byType(CallToastLayer);

/// Your plan's toast, while it shows.
final planToasts = find.byType(PlanToastStay);

/// What [finder] finds in your plan's toasts.
Finder inPlanToasts(Finder finder) =>
    descendant(of: planToasts, matching: finder);

/// What Paddle charges next, [amount] in cents, in dollars, [at].
PlanCharge dollars(String amount, {required DateTime at}) =>
    (at: at, amount: amount, currency: 'USD');

/// A machine's keeping of what your plan's toasts told, held in memory in
/// place of its file, as it writes and reads it ([PlanToldFile.encode] and
/// [PlanToldFile.decode]), so that a test starts the window again on what
/// the last one kept.
class KeptPlanTold extends PlanToldFile {
  KeptPlanTold() : super(File('kept-in-memory'));

  String? _kept;

  @override
  Future<PlansTold> read() async => now;

  @override
  Future<void> write(PlansTold told) async => _kept = PlanToldFile.encode(told);

  /// What it keeps now, as the next window reads it.
  PlansTold get now => switch (_kept) {
    final kept? => PlanToldFile.decode(kept),
    null => PlanToldFile.nothingTold,
  };

  /// The window's overrides, to start with what it keeps and keep what its
  /// toasts tell.
  List<Override> get overrides => [
    planToldFileProvider.overrideWithValue(this),
    planToldAtStartProvider.overrideWithValue(now),
  ];
}

/// Clicks [finder], and lets what it moves come to rest, as the R's menu
/// rising.
Future<void> clickAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

/// The fake server, whose sign-ins wait for [held] while it's set, as
/// one asked while Ruddr's cloud is slow to answer.
class HeldSignIn extends FakeBackend {
  HeldSignIn({super.chats, super.account, super.clock});

  /// What the next sign-in waits for, while it's set.
  Completer<void>? held;

  @override
  Future<String> signIn({PlanCycle? checkout}) async {
    if (held case final waits?) await waits.future;
    return super.signIn(checkout: checkout);
  }
}

/// The fake server, whose sign-in starts at once, its watch reading the
/// machine signing in, while its answer to the window's call waits for
/// [signInAnswer], as when the watch's word comes ahead of the call's.
class LateSignInAnswer extends FakeBackend {
  LateSignInAnswer({super.chats, super.account, super.clock});

  /// What the sign-in's answer waits for.
  final signInAnswer = Completer<void>();

  @override
  Future<String> signIn({PlanCycle? checkout}) async {
    final link = await super.signIn(checkout: checkout);
    await signInAnswer.future;
    return link;
  }
}

/// The fake server, whose account no reading has come from yet, as before
/// the server first answers.
class UnreadAccount extends FakeBackend {
  UnreadAccount({super.chats});

  @override
  Stream<Account> watchAccount() => StreamController<Account>().stream;
}
