import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/account.dart';
import '../theme/form_factor.dart' show onPhoneProvider;
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../widgets/toast.dart';
import 'account.dart' show accountProvider;
import 'call_toast.dart' show CallToastLayer;
import 'message_text.dart' show launchLinkProvider;
import 'time.dart';
import 'window_place.dart' show keptFileHere, writeWhole;

// Your plan, behind the R (payments.md, *Your plan, in the app*; design
// page 79's #r-in, rules 6 and 7, and the payments page's #paying, rules 1,
// 2 and 4): what its menu says of it, the toasts it shows once, and its
// page on the site, which every link opens in your browser, as the app
// runs no payment of its own.

/// The plan [plan] holds, as the R's menu says it under its head: where it
/// stands, then for a trial what it charges after it and the card, at
/// [now]. One the app doesn't know says nothing ([heldPlanOf]).
///
/// The trial's two lines are the payments page's, #paying; a renewal's is
/// page 79's, #r-in; a declined card's is in its toast's words; the rest
/// are the coordinator's, on A286.
List<String> planLines(HeldPlan plan, DateTime now) {
  String day(DateTime at) => aheadDayLabel(at, now);
  final card = switch (plan.card) {
    final last4? => 'card ending $last4',
    null => null,
  };
  switch (plan.status) {
    case PlanStatus.trialing:
      final charge = switch (plan.nextCharge) {
        final charge? => switch (moneyLabel(charge.amount, charge.currency)) {
          final money? => 'Then $money${perCycle(plan.cycle)}',
          null => null,
        },
        null => null,
      };
      return [
        switch (plan.trialEndsAt) {
          final ends? => 'In its 7 days, until ${day(ends)}',
          null => 'In its 7 days',
        },
        if ([?charge, ?card] case final then when then.isNotEmpty)
          then.join(' · '),
      ];
    case PlanStatus.active:
      return switch ((plan.through, plan.nextCharge, plan.until)) {
        (PlanHolding.paddle, final charge?, _) => [
          ['Renews ${day(charge.at)}', ?card].join(' · '),
        ],
        (PlanHolding.grant, _, final until?) => ['Granted until ${day(until)}'],
        _ => const [],
      };
    case PlanStatus.pastDue:
      return [
        switch (plan.card) {
          final last4? => 'Your card ending $last4 was declined',
          null => 'Your card was declined',
        },
      ];
    case PlanStatus.cancelAhead:
      return [
        switch (plan.until) {
          final until? => 'Cancelled, ends ${day(until)}',
          null => 'Cancelled',
        },
      ];
    case PlanStatus.ended:
      // No date until the cloud carries when it ended (the coordinator on
      // A286, 2).
      return const ['Your plan ended'];
  }
}

/// How often a plan of [cycle] charges, after its amount: " a month", " a
/// year", or nothing with none.
String perCycle(PlanCycle? cycle) => switch (cycle) {
  PlanCycle.monthly => ' a month',
  PlanCycle.yearly => ' a year',
  null => '',
};

/// [amount], in [currency]'s smallest unit, as text, such as "999", in its
/// major units, as Ruddr's site writes money (ruddr_cloud_site's
/// `moneyOf`): "$9.99", "$99" for a whole amount, and a currency other
/// than the dollar, which the plans aren't priced in, by its code, as "EUR
/// 99". None for an amount that isn't a whole number. Written again here,
/// since no package reaches both the app and the site.
String? moneyLabel(String amount, String currency) {
  final cents = int.tryParse(amount);
  if (cents == null) return null;
  final figure = (cents / 100).toStringAsFixed(cents % 100 == 0 ? 0 : 2);
  return currency == 'USD' ? '\$$figure' : '$currency $figure';
}

/// Opens your plan's page on Ruddr's site in your browser, signed in as
/// your account, as Manage your plan and Update card do: the server gives
/// the link, once, and the browser opens it, so nothing is paid in the app
/// (payments.md, *The paywall*).
Future<void> openPlanPage(WidgetRef ref) async {
  final backend = ref.read(backendProvider);
  final open = ref.read(launchLinkProvider);
  try {
    final link = await backend.planPageLink();
    await open(Uri.parse(link), mode: LaunchMode.externalApplication);
  } on Refused {
    // Ruddr's cloud out of reach, or the machine signed out meanwhile, as
    // the R then says itself.
  } catch (error, stack) {
    // The server out of reach, which the bar's foot says.
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription("while opening your plan's page"),
      ),
    );
  }
}

/// The toasts your plan shows, each once (payments.md, *Your plan, in the
/// app*): a declined card's, and the trial's on the day before its first
/// charge.
enum PlanToast { declined, trialEnds }

/// What this machine has told of one account's plan in its toasts: the
/// decline whose toast showed last, by when Paddle failed to charge, or,
/// for one Paddle gave no time for, when its toast showed, until a read of
/// that account's plan isn't past due; and the trial whose last day's did,
/// by when it ends.
typedef PlanTold = ({DateTime? declined, DateTime? trialEnds});

/// What this machine has told of each account's plan ([PlanTold]), by the
/// account's id ([SignedIn.id]), which stays through its passes, as you
/// may sign in to another account on it and back, each told its own. An
/// account the server reads no id for is told under none, "".
typedef PlansTold = Map<String, PlanTold>;

/// How long before a trial ends its toast shows: the day before the first
/// charge.
const trialToastAhead = Duration(days: 1);

/// The toast [plan] asks for at [now] that [told], its account's, hasn't
/// told, all it asks for with [PlanToldFile.untold]: its card's, while it's
/// past due, as Paddle failed to charge it, and the trial's, in the day
/// before its first charge; each with what it tells of, when Paddle
/// failed, none when Paddle gave no time, or when the trial ends.
///
/// A decline is told once Paddle failed no later than the one told, so
/// that one told with no time, by when its toast showed, isn't told again
/// as a later read gives when Paddle failed; one with no time is told
/// while any decline is.
({PlanToast toast, DateTime? of})? _toastDue(
  HeldPlan plan,
  PlanTold told,
  DateTime now,
) {
  if (plan.status == PlanStatus.pastDue) {
    return switch ((plan.declinedAt, told.declined)) {
      (null, null) => (toast: PlanToast.declined, of: null),
      (final at?, null) => (toast: PlanToast.declined, of: at),
      (final at?, final told?) when at.isAfter(told) => (
        toast: PlanToast.declined,
        of: at,
      ),
      _ => null,
    };
  }
  if ((plan.status, plan.trialEndsAt) case (PlanStatus.trialing, final ends?)
      when !(told.trialEnds?.isAtSameMomentAs(ends) ?? false) &&
          !now.isBefore(ends.subtract(trialToastAhead)) &&
          now.isBefore(ends)) {
    return (toast: PlanToast.trialEnds, of: ends);
  }
  return null;
}

/// When what [_toastDue] says of [plan] changes after [now]: as its
/// trial's last day starts, and as it ends.
DateTime? _toastChange(HeldPlan plan, DateTime now) {
  if ((plan.status, plan.trialEndsAt) case (PlanStatus.trialing, final ends?)) {
    final starts = ends.subtract(trialToastAhead);
    if (now.isBefore(starts)) return starts;
    if (now.isBefore(ends)) return ends;
  }
  return null;
}

/// The file this machine keeps what your plan's toasts told in, beside the
/// window's other files ([keptFileHere]), so that each shows once, through
/// a restart.
class PlanToldFile {
  PlanToldFile(this.file);

  final File file;

  /// `plan_told.json` where the app keeps its files on this machine. None
  /// without a folder for it.
  static PlanToldFile? here() => switch (keptFileHere('plan_told.json')) {
    final file? => PlanToldFile(file),
    null => null,
  };

  /// What's kept; nothing told while nothing is, or what's kept can't be
  /// read as it.
  Future<PlansTold> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return nothingTold;
    }
  }

  /// Keeps [told], whole or not at all ([writeWhole]).
  Future<void> write(PlansTold told) => writeWhole(file, encode(told));

  /// Nothing told yet, of any account.
  static const PlansTold nothingTold = {};

  /// Nothing told yet of an account.
  static const PlanTold untold = (declined: null, trialEnds: null);

  /// [kept] as what was told, account by account; nothing of an account
  /// for what says neither.
  static PlansTold decode(String kept) {
    DateTime? at(Object? kept) =>
        kept is String ? DateTime.tryParse(kept) : null;
    PlanTold toldOf(Object? kept) => switch (kept) {
      final Map<String, Object?> kept => (
        declined: at(kept['declined']),
        trialEnds: at(kept['trialEnds']),
      ),
      _ => untold,
    };
    try {
      if (jsonDecode(kept) case final Map<String, Object?> accounts) {
        return {
          for (final MapEntry(:key, :value) in accounts.entries)
            if (toldOf(value) case final told when told != untold) key: told,
        };
      }
    } on FormatException {
      // Not what was told.
    }
    return nothingTold;
  }

  static String encode(PlansTold told) => jsonEncode({
    for (final MapEntry(key: account, value: told) in told.entries)
      if (told != untold)
        account: {
          if (told.declined case final at?) 'declined': at.toIso8601String(),
          if (told.trialEnds case final at?) 'trialEnds': at.toIso8601String(),
        },
  });
}

/// Where this machine keeps what your plan's toasts told, which `main`
/// sets; none in tests, unless one gives it.
final planToldFileProvider = Provider<PlanToldFile?>((ref) => null);

/// What your plan's toasts had told as the window started, as kept
/// ([PlanToldFile]), which `main` sets.
final planToldAtStartProvider = Provider<PlansTold>(
  (ref) => PlanToldFile.nothingTold,
);

/// One of your plan's toasts as it shows: which, for the account it tells
/// of, by its id ([PlansTold]), and its plan, and what it tells of, when
/// Paddle failed, none when Paddle gave no time, or when the trial ends.
typedef PlanToastShown = ({
  PlanToast toast,
  String account,
  HeldPlan plan,
  DateTime? of,
});

/// Your plan's toast that shows, on the desktop, as the plan your account
/// holds asks for it: each once for each account on this machine, through
/// a restart, kept in its file ([PlanToldFile]) as it takes its place
/// ([PlanToasts.shows]), so that one waiting behind a call's toast still
/// shows after a restart. It goes as soon as that plan asks for it no more,
/// as you sign out or the card is fixed, and is looked at again each time
/// the app comes back to the front, whose timer may not have run while it
/// was away, as while the computer slept.
final planToastProvider = NotifierProvider<PlanToasts, PlanToastShown?>(
  PlanToasts.new,
);

class PlanToasts extends Notifier<PlanToastShown?> {
  /// What the toasts told so far, on this machine, account by account.
  late PlansTold _told;

  /// When what the toasts ask for changes next, as the trial's last day
  /// starts.
  Timer? _next;

  /// The keeping of each change so far, in turn.
  Future<void> _kept = Future.value();

  @override
  PlanToastShown? build() {
    _told = ref.read(planToldAtStartProvider);
    final front = AppLifecycleListener(onResume: _look);
    ref.onDispose(() {
      _next?.cancel();
      front.dispose();
    });
    ref.listen(accountProvider, (_, _) => _look());
    return _due();
  }

  /// Once what's told is kept, as the next window reads it.
  Future<void> kept() => _kept;

  /// Your account, by its id ([PlansTold]), and the plan it holds; none
  /// signed out, before it's read, or on the phone, which shows no toast
  /// (payments.md, *The phone*).
  ({String account, HeldPlan held})? _held() {
    if (ref.read(onPhoneProvider)) return null;
    return switch (ref.read(accountProvider).value) {
      SignedIn(:final id, :final held?) => (account: id ?? '', held: held),
      _ => null,
    };
  }

  /// Looks again at the plan your account holds: the toast that shows goes
  /// once it asks for it no more, and one it asks for that wasn't told
  /// shows.
  void _look() {
    if (state case final shown? when !_asks(shown)) state = null;
    if (_due() case final due?) state = due;
  }

  /// Whether the plan your account holds still asks for a toast as [shown]:
  /// the same account's, of the same kind, as a card still declined, even
  /// as a later read gives when Paddle failed.
  bool _asks(PlanToastShown shown) {
    final yours = _held();
    if (yours == null || yours.account != shown.account) return false;
    final now = ref.read(clockProvider).now();
    return _toastDue(yours.held, PlanToldFile.untold, now)?.toast ==
        shown.toast;
  }

  /// The toast the plan your account holds asks for now that the machine
  /// hasn't told of that account, told once it shows ([shows]); and, until
  /// it's due, a look again when it is. A read of the plan that isn't past
  /// due ends the decline told of its account.
  PlanToastShown? _due() {
    _next?.cancel();
    _next = null;
    final yours = _held();
    if (yours == null) return null;
    final (:account, :held) = yours;
    final now = ref.read(clockProvider).now();
    if (_toastChange(held, now) case final at?) {
      _next = Timer(at.difference(now), _look);
    }
    final told = _told[account] ?? PlanToldFile.untold;
    if (held.status != PlanStatus.pastDue && told.declined != null) {
      _keep(account, (declined: null, trialEnds: told.trialEnds));
    }
    return switch (_toastDue(held, told, now)) {
      final due? => (
        toast: due.toast,
        account: account,
        plan: held,
        of: due.of,
      ),
      null => null,
    };
  }

  /// Tells [shown] of its account, as it takes its place where toasts show
  /// ([PlanToastStay]), so that it doesn't show again: a decline Paddle gave
  /// no time for, as of now. One that no longer shows, drawn again only as
  /// it leaves, tells nothing.
  void shows(PlanToastShown shown) {
    if (state != shown) return;
    final told = _told[shown.account] ?? PlanToldFile.untold;
    _keep(shown.account, switch (shown.toast) {
      PlanToast.declined => (
        declined: shown.of ?? ref.read(clockProvider).now(),
        trialEnds: told.trialEnds,
      ),
      PlanToast.trialEnds => (declined: told.declined, trialEnds: shown.of),
    });
  }

  /// Keeps [told] as what's told of [account], after each change before it
  /// ([kept]).
  void _keep(String account, PlanTold told) {
    final all = {..._told, account: told};
    _told = all;
    if (ref.read(planToldFileProvider) case final file?) {
      _kept = _kept.then((_) => file.write(all)).catchError((Object _) {});
    }
  }

  /// Takes [shown] down, as its time is up or its button opens the site.
  void gone(PlanToastShown shown) {
    if (state == shown) state = null;
  }
}

/// One of your plan's toasts where a call's stands ([CallToastLayer]), as
/// the payments page draws the declined card's at the window's top right
/// (#paying, rule 4), [shown] as [planToastProvider] has it: told as it
/// takes its place ([PlanToasts.shows]), it stays its time, and goes as
/// it's up or its button opens your plan's page in your browser
/// ([openPlanPage]). A declined card's says so, with Update card; the
/// trial's, on the day before its first charge, says what it charges then,
/// with Manage your plan.
class PlanToastStay extends HookConsumerWidget {
  const PlanToastStay({required super.key, required this.shown});

  final PlanToastShown shown;

  /// Its key where toasts take each other's place ([ToastSwitcher]).
  static Key keyOf(PlanToastShown shown) =>
      ValueKey(('plan', shown.account, shown.toast, shown.of));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toasts = ref.read(planToastProvider.notifier);
    useEffect(() {
      toasts.shows(shown);
      return null;
    }, [keyOf(shown)]);
    return ToastStay(
      shown: keyOf(shown),
      onGone: () => toasts.gone(shown),
      child: _PlanToast(
        toast: shown.toast,
        plan: shown.plan,
        now: ref.read(clockProvider).now(),
        onOpen: () {
          toasts.gone(shown);
          openPlanPage(ref);
        },
      ),
    );
  }
}

/// One of your plan's toasts (app.css's `.toast`; #paying's
/// `#declinedToast`): a declined card's, in the payments page's words, with
/// Update card; or the trial's, its words the coordinator's on A286, with
/// Manage your plan.
class _PlanToast extends StatelessWidget {
  const _PlanToast({
    required this.toast,
    required this.plan,
    required this.now,
    required this.onOpen,
  });

  final PlanToast toast;
  final HeldPlan plan;
  final DateTime now;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final (head, line, action) = switch (toast) {
      PlanToast.declined => (
        'Your card was declined',
        'Paddle will try it again. Ruddr keeps working meanwhile.',
        'Update card',
      ),
      PlanToast.trialEnds => (
        'Your 7 days end tomorrow',
        switch (plan.nextCharge) {
          final charge? => switch (moneyLabel(charge.amount, charge.currency)) {
            final money? =>
              'Then $money${perCycle(plan.cycle)} '
                  'from ${aheadDayLabel(charge.at, now)}.',
            null => null,
          },
          null => null,
        },
        'Manage your plan',
      ),
    };
    return ToastFrame(
      child: ToastBody(
        head: Text(
          head,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: sizes.rowName,
            fontWeight: FontWeight.w600,
            color: palette.ink,
          ),
        ),
        line: switch (line) {
          final line? => Text(
            line,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: sizes.rowText, color: palette.ink3),
          ),
          null => null,
        },
        action: action,
        onOpen: onOpen,
      ),
    );
  }
}
