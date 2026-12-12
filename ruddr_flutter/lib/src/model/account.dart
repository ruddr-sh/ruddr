import 'package:flutter/foundation.dart';

/// Where this machine stands with its Ruddr account, as the server's watch
/// tells it (S418; payments.md, *Signing in and the pass*): signed out,
/// signing in through your browser, or signed in. No Ruddr works signed
/// out (sign-in/p1 C): the window then holds only the sign-in.
@immutable
sealed class Account {
  const Account();
}

/// Signed out: the sign-in takes the window.
final class SignedOut extends Account {
  const SignedOut();

  @override
  bool operator ==(Object other) => other is SignedOut;

  @override
  int get hashCode => (SignedOut).hashCode;
}

/// Signing in through your browser: the [link] it opens, ruddr.sh's sign-in
/// page, which works until [endsAt]. Once your browser finished it, the
/// server collects it and the watch reads [SignedIn]; a link that ends
/// unfinished, or a cancel, reads [SignedOut] again, with nothing kept.
final class SigningIn extends Account {
  const SigningIn({required this.link, required this.endsAt});

  final String link;
  final DateTime endsAt;

  @override
  bool operator ==(Object other) =>
      other is SigningIn && other.link == link && other.endsAt == endsAt;

  @override
  int get hashCode => Object.hash(link, endsAt);
}

/// Signed in, with the [plan] its pass names, as the pass words it, such as
/// `anywhere`: the raw word, so that a plan the cloud adds still reads
/// (SPEC §12.1); and when the pass ends, [until]. Both are none while it
/// holds no pass yet.
final class SignedIn extends Account {
  const SignedIn({this.plan, this.until});

  final String? plan;
  final DateTime? until;

  @override
  bool operator ==(Object other) =>
      other is SignedIn && other.plan == plan && other.until == until;

  @override
  int get hashCode => Object.hash(plan, until);
}

/// A stage this app doesn't know, from a newer server: it reads as no
/// reading at all, so that a newer server never locks an older app out
/// (SPEC §12.1).
final class AccountUnknown extends Account {
  const AccountUnknown();

  @override
  bool operator ==(Object other) => other is AccountUnknown;

  @override
  int get hashCode => (AccountUnknown).hashCode;
}
