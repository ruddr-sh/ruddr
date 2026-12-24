import 'package:flutter/foundation.dart';

/// Where this machine stands with its Ruddr account, as the server's watch
/// tells it (S418; payments.md, *Signing in and the plan*): signed out,
/// signing in through your browser, or signed in. Nothing on the desk waits
/// on it (go-to-market/p1 A): signing in is for Anywhere.
@immutable
sealed class Account {
  const Account();
}

/// Signed out: the R's menu offers Sign in.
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

/// Signed in, to the account whose [id] Ruddr's cloud gives it, which
/// stays the same through its plans; with the [plan] it holds, as the
/// server words it, such as `anywhere`: the raw word, so that a plan the
/// cloud adds still reads (SPEC §12.1); its account's [email], none while
/// it has none; and when that ends unless the cloud says more, [until].
/// Each but the id is none while the account holds nothing, and until the
/// cloud first says. [held] is that plan as Ruddr's cloud last read it for
/// the R (S419; payments.md, *Your plan, in the app*): none until it's
/// read, and for one the app doesn't know.
final class SignedIn extends Account {
  const SignedIn({this.id, this.plan, this.email, this.until, this.held});

  final String? id;
  final String? plan;
  final String? email;
  final DateTime? until;
  final HeldPlan? held;

  @override
  bool operator ==(Object other) =>
      other is SignedIn &&
      other.id == id &&
      other.plan == plan &&
      other.email == email &&
      other.until == until &&
      other.held == held;

  @override
  int get hashCode => Object.hash(id, plan, email, until, held);
}

/// The plans the cloud sells (payments.md, *What's sold*): Anywhere alone,
/// since the cloud dropped Desk (afd41bff).
enum PlanName { anywhere }

/// How often a plan charges.
enum PlanCycle { monthly, yearly }

/// How an account holds its plan: its subscription at Paddle, a grant the
/// admin made, or the admin's own.
enum PlanHolding { paddle, grant, admin }

/// Where a plan stands: in its 7 days, before its first charge; paid,
/// granted or the admin's; with a charge declined, which Paddle tries
/// again; with a cancel ahead, at its period's end; or ended.
enum PlanStatus { trialing, active, pastDue, cancelAhead, ended }

/// Anywhere's price by the month, as ruddr.sh sells it (A438; payments.md,
/// *The paywall*), which the R's offer names: [amount] in the [currency]'s
/// smallest unit, as text, such as "999" for $9.99, and the currency as ISO
/// 4217 codes it, such as "USD".
typedef AnywherePrice = ({String amount, String currency});

/// What an account's plan charges next, [at], its taxes in: [amount] in
/// the [currency]'s smallest unit, as text, such as "999" for $9.99, and
/// the currency as ISO 4217 codes it, such as "USD".
typedef PlanCharge = ({DateTime at, String amount, String currency});

/// The plan an account holds, as Ruddr's cloud reads it (S419): its [plan]
/// and [cycle], how it's held, [through], and its [status]; when it stops,
/// [until], a grant's end or a cancel's ahead; when its trial ends,
/// [trialEndsAt]; its [nextCharge]; the last four digits of the [card] it
/// charges; and when Paddle last failed to charge it, [declinedAt].
@immutable
final class HeldPlan {
  const HeldPlan({
    required this.plan,
    this.cycle,
    required this.through,
    required this.status,
    this.until,
    this.trialEndsAt,
    this.nextCharge,
    this.card,
    this.declinedAt,
  });

  final PlanName plan;
  final PlanCycle? cycle;
  final PlanHolding through;
  final PlanStatus status;
  final DateTime? until;
  final DateTime? trialEndsAt;
  final PlanCharge? nextCharge;
  final String? card;
  final DateTime? declinedAt;

  /// Whether it waits on you, as the R's dot says (payments.md, *Your plan,
  /// in the app*): with a declined card, a cancel ahead, or ended.
  bool get waits => switch (status) {
    PlanStatus.pastDue || PlanStatus.cancelAhead || PlanStatus.ended => true,
    PlanStatus.trialing || PlanStatus.active => false,
  };

  @override
  bool operator ==(Object other) =>
      other is HeldPlan &&
      other.plan == plan &&
      other.cycle == cycle &&
      other.through == through &&
      other.status == status &&
      other.until == until &&
      other.trialEndsAt == trialEndsAt &&
      other.nextCharge == nextCharge &&
      other.card == card &&
      other.declinedAt == declinedAt;

  @override
  int get hashCode => Object.hash(
    plan,
    cycle,
    through,
    status,
    until,
    trialEndsAt,
    nextCharge,
    card,
    declinedAt,
  );

  @override
  String toString() =>
      'HeldPlan(${plan.name}${cycle == null ? '' : ' ${cycle!.name}'}, '
      '${through.name}, ${status.name}'
      '${until == null ? '' : ', until $until'}'
      '${trialEndsAt == null ? '' : ', trial ends $trialEndsAt'}'
      '${nextCharge == null ? '' : ', next $nextCharge'}'
      '${card == null ? '' : ', card $card'}'
      '${declinedAt == null ? '' : ', declined $declinedAt'})';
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
