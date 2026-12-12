import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/shell/account.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart';

import 'motion.dart';

// Ruddr signed in, or asked to sign in (sign-in/p1 C; design page 79): the
// sign-in that holds the window signed out, and the R at the bar's right
// end, signed in.

/// The sign-in, which holds the window, or the phone, while signed out.
final signInView = find.byType(SignIn);

/// What [finder] finds in the sign-in.
Finder inSignIn(Finder finder) =>
    find.descendant(of: signInView, matching: finder);

/// The R at the bar's right end, by its tip.
final theR = find.byWidgetPredicate(
  (widget) => widget is Tip && widget.tip == 'Ruddr: your plan',
);

/// The R's menu, risen from it.
final accountMenu = find.byType(AccountMenu);

/// What [finder] finds in the R's menu.
Finder inAccountMenu(Finder finder) =>
    find.descendant(of: accountMenu, matching: finder);

/// Clicks [finder], and lets what it moves come to rest: the sign-in
/// crossing with the shell, or the R's menu rising.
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
  Future<String> signIn() async {
    if (held case final waits?) await waits.future;
    return super.signIn();
  }
}

/// The fake server, whose account no reading has come from yet, as before
/// the server first answers.
class UnreadAccount extends FakeBackend {
  UnreadAccount({super.chats});

  @override
  Stream<Account> watchAccount() => StreamController<Account>().stream;
}
