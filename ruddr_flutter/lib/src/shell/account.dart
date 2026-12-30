import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/account.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/cross_fade.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/turning.dart';
import '../widgets/view_swap.dart';
import 'copy_well.dart';
import 'feedback.dart' show AnswerSheet;
import 'message_text.dart' show launchLinkProvider;
import 'pair_phone.dart' show thisPcProvider;
import 'plan.dart';
import 'sent_once.dart' show askUntilAnswered;
import 'star_ask.dart' show starAskProvider;
import 'time.dart';
import 'window_frame.dart' show windowFrameProvider;
import 'window_keys.dart' show Keys;

/// Where this machine stands with its Ruddr account (S418; payments.md,
/// *Signing in and the plan*), as the server's watch tells it: none until
/// its first reading.
final accountProvider = StreamProvider<Account>(
  (ref) => ref.watch(backendProvider).watchAccount(),
);

/// Has what you may just have finished in your browser asked of ruddr.sh at
/// once, as the app opens and each time it comes to the front (S784), its
/// window on a PC, whatever its size, and the app on a phone: a sign-in or a
/// checkout the server waits for, whichever window started it, and on the
/// phone from the link the desktop's R gives; and, signed in with no plan, or
/// once it ended, a plan that began another way, as a gift, on the site or by
/// a card that took its time (S891; payments.md, *What the R shows, your
/// server holds*), which the server asks for once a minute at most.
///
/// It reads where the account stands then, once, from the server, as what a
/// phone knew of it is from before it went behind ([accountProvider]); and
/// it asks nothing signed out, nor while a plan is held. It asks until
/// the server answers ([askUntilAnswered]; A609): an ask the connection lost,
/// as a phone's that changes networks, goes again once the server is reached,
/// by where the account stands by then. An older server doesn't say that it
/// looks for a plan: the window that started the checkout asks then, as it
/// waits for it ([SignInAsked.checkout]; A438). It goes by the front's own
/// changes, never by what a frame drew: a phone behind draws none.
final accountAtFrontProvider = Provider<void>((ref) {
  final backend = ref.watch(backendProvider);
  Completer<void>? asking;
  ref.onDispose(() => asking?.complete());
  bool checkoutHere() {
    if (!ref.read(signInAskProvider.exists)) return false;
    final checkout = ref.read(signInAskProvider).checkout;
    return checkout != null &&
        ref.read(clockProvider).now().isBefore(checkout.until);
  }

  bool waits(Account account) => switch (account) {
    SigningIn() => true,
    final SignedIn account =>
      !account.holdsPlan || (account.looksForPlan ?? checkoutHere()),
    SignedOut() || AccountUnknown() => false,
  };

  void ask() {
    // The last front's ask, still unanswered, ends for this one.
    asking?.complete();
    final ended = (asking = Completer<void>()).future;
    // Whether it's the ask that the connection may lose, which goes again;
    // the watch before it opens again by itself.
    var asks = false;
    askUntilAnswered(
      backend.reach,
      () async {
        asks = false;
        final standing = StreamIterator(backend.watchAccount());
        unawaited(ended.then((_) => standing.cancel()));
        final waiting = await standing.moveNext() && waits(standing.current);
        unawaited(standing.cancel());
        if (!waiting) return;
        asks = true;
        await backend.readPlan(atFront: true);
      },
      ended: ended,
      again: () => asks,
    ).ignore();
  }

  final focused = ref.watch(windowFrameProvider)?.focused;
  if (focused == null) {
    final front = AppLifecycleListener(onResume: ask);
    ref.onDispose(front.dispose);
    ask();
    return;
  }
  void moved() {
    if (focused.value) ask();
  }

  focused.addListener(moved);
  ref.onDispose(() => focused.removeListener(moved));
  moved();
});

/// Where Sign in, or the offer's Start or Renew, stands as you clicked it:
/// [asking] from the click until your browser opens at the link the server
/// made, or Cancel is clicked; [refused], the server's words for why it
/// refused the last sign-in, until Sign in is clicked again; [ended], when
/// the last sign-in's link ran out unfinished, until Sign in again is
/// clicked or Ruddr is signed in; and [checkout], the checkout your browser
/// opened, its [Checkout.link] and when the wait for it ends, from Start or
/// Renew until your account holds a plan, Cancel is clicked, or the machine
/// signs out (A438).
typedef SignInAsked = ({
  bool asking,
  String? refused,
  DateTime? ended,
  Checkout? checkout,
});

/// A checkout your browser opened from the offer (A438): the [link] it
/// opened, to copy, and [until] when the R's menu waits for the plan it
/// buys, as long as the server looks for it ([checkoutLasts]).
typedef Checkout = ({String link, DateTime until});

/// How long the R's menu waits for the plan a checkout buys, as the server
/// looks for it.
const checkoutLasts = Duration(minutes: 30);

/// Sign in as you click it in the R's menu ([AccountMenu]): kept apart
/// from the menu, so that a sign-in asked goes on, and a link that ran out
/// is said, as the menu closes and opens again (design page 79, rule 4).
final signInAskProvider = NotifierProvider<SignInAsk, SignInAsked>(
  SignInAsk.new,
);

class SignInAsk extends Notifier<SignInAsked> {
  /// Whether Cancel was clicked on the sign-in under way, so that its end
  /// says nothing: you cancelled it (the coordinator on A299, 2).
  bool _cancelled = false;

  /// The sign-in asked last, until the server answers it or Cancel lets it
  /// go, so that an answer that comes after Cancel opens nothing.
  Object? _asking;

  @override
  SignInAsked build() {
    ref.listen(accountProvider, (was, now) {
      final account = now.value;
      final cancelled = _cancelled;
      if (account is! SigningIn) _cancelled = false;
      switch ((was?.value, account)) {
        // A sign-in starts, or Ruddr is in: what the last one left goes.
        case (_, SigningIn() || SignedIn()) when state.ended != null:
          state = _with(ended: null);
        // Its link ran out unfinished, at its end (design page 79, rule 5).
        case (SigningIn(:final endsAt), SignedOut()) when !cancelled:
          state = _with(ended: endsAt);
        case _:
          break;
      }
      // Your account holds a plan, or the machine signed out: the checkout
      // waited for is over (A438).
      if (state.checkout != null &&
          switch (account) {
            final SignedIn account => offerOf(account) == null,
            SignedOut() => true,
            _ => false,
          }) {
        state = _with(checkout: null);
      }
    });
    return (asking: false, refused: null, ended: null, checkout: null);
  }

  /// The state as it is, but for what's named.
  SignInAsked _with({
    bool? asking,
    Object? refused = _same,
    Object? ended = _same,
    Object? checkout = _same,
  }) => (
    asking: asking ?? state.asking,
    refused: identical(refused, _same) ? state.refused : refused as String?,
    ended: identical(ended, _same) ? state.ended : ended as DateTime?,
    checkout: identical(checkout, _same)
        ? state.checkout
        : checkout as Checkout?,
  );

  /// Asks the server for a sign-in and opens your browser at its link,
  /// unless Cancel was clicked before the server answered: with [checkout],
  /// as the offer's Start asks, one that goes on to Anywhere's checkout
  /// each [checkout], which the menu then waits for once you're in (A438).
  /// A click while one is asked asks nothing more, so its link opens once.
  /// The link's end that the menu said goes as it's clicked (the
  /// coordinator on A299, 3).
  Future<void> ask({PlanCycle? checkout}) async {
    if (state.asking) return;
    final asking = _asking = Object();
    state = (asking: true, refused: null, ended: null, checkout: null);
    final backend = ref.read(backendProvider);
    final open = ref.read(launchLinkProvider);
    final clock = ref.read(clockProvider);
    String? opened;
    try {
      final link = await backend.signIn(checkout: checkout);
      // Cancelled as the server answered: it opens nothing.
      if (!identical(_asking, asking)) return;
      await open(Uri.parse(link), mode: LaunchMode.externalApplication);
      opened = link;
    } on Refused catch (refusal) {
      if (ref.mounted && identical(_asking, asking)) {
        _asking = null;
        state = (
          asking: false,
          refused: refusal.reason,
          ended: null,
          checkout: null,
        );
      }
      return;
    } catch (error, stack) {
      // The server out of reach, which the bar's foot says.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription('while signing in'),
        ),
      );
    }
    if (ref.mounted && identical(_asking, asking)) {
      _asking = null;
      state = _with(
        asking: false,
        refused: null,
        checkout: switch ((checkout, opened)) {
          (_?, final link?) => (
            link: link,
            until: clock.now().add(checkoutLasts),
          ),
          _ => null,
        },
      );
    }
  }

  /// Asks the server for a link to Anywhere's checkout each [cycle], signed
  /// in, as the offer's Start and Renew do (A438), and opens your browser
  /// at it: the menu then waits for the plan it buys, which the server
  /// looks for. A click while one is asked asks nothing more. One the
  /// server refuses, as Ruddr's cloud out of reach, opens nothing and
  /// waits for nothing, as Manage your plan's.
  Future<void> checkout(PlanCycle cycle) async {
    if (state.asking) return;
    final asking = _asking = Object();
    state = _with(asking: true, checkout: null);
    final backend = ref.read(backendProvider);
    final open = ref.read(launchLinkProvider);
    final clock = ref.read(clockProvider);
    Checkout? waits;
    try {
      final link = await backend.checkoutLink(cycle);
      if (!identical(_asking, asking)) return;
      await open(Uri.parse(link), mode: LaunchMode.externalApplication);
      waits = (link: link, until: clock.now().add(checkoutLasts));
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
          context: ErrorDescription("while opening Anywhere's checkout"),
        ),
      );
    }
    if (ref.mounted && identical(_asking, asking)) {
      _asking = null;
      state = _with(asking: false, checkout: waits);
    }
  }

  /// Asks the server to cancel the sign-in under way, as Cancel does: the
  /// menu offers Sign in again, with nothing to say of it, and the sign-in
  /// asked opens nothing as the server answers it. One the server couldn't
  /// take goes on, its link's end said as it comes. Signed in, waiting for
  /// a checkout, it waits no more: the menu offers Anywhere again, and the
  /// server's looks end by themselves (A438).
  Future<void> cancel() async {
    if (ref.read(accountProvider).value is SignedIn) {
      _asking = null;
      state = _with(asking: false, checkout: null);
      return;
    }
    _cancelled = true;
    if (_asking != null || state.checkout != null) {
      _asking = null;
      state = _with(asking: false, checkout: null);
    }
    try {
      await ref.read(backendProvider).cancelSignIn();
    } on Object {
      // The server out of reach, which the bar's foot says.
      _cancelled = false;
    }
  }
}

/// What the R offers (A438; payments.md, *The paywall*, *Starting*): Anywhere
/// to [start], 7 days free, or to [renew] once a plan ended.
enum Offer { start, renew }

/// What the R offers where the machine stands, [account] (page 110, rules
/// 1, 4 and 5), by its plan as last read, which the R reads again as it
/// opens: [Offer.renew] once that plan ended, though what the account
/// holds, read once a day, still names it; none while it holds, a plan
/// given too. Before the plan is read, by what the account holds: none
/// while it names a plan. [Offer.start] otherwise: signed out, signing in,
/// and signed in to an account that never held one.
Offer? offerOf(Account? account) => switch (account) {
  SignedIn(:final held?) => switch (held.status) {
    PlanStatus.ended => Offer.renew,
    PlanStatus.trialing ||
    PlanStatus.active ||
    PlanStatus.pastDue ||
    PlanStatus.cancelAhead => null,
  },
  SignedIn(plan: _?) => null,
  _ => Offer.start,
};

/// Where the R's menu opens from but the R (A438): the toast of a phone
/// just paired, whose Anywhere opens it on the offer.
final accountMenuAsksProvider = Provider<PopoverAsks>((ref) {
  final asks = PopoverAsks();
  ref.onDispose(asks.dispose);
  return asks;
});

/// Anywhere's price by the month, as ruddr.sh sells it, for the R's offer
/// (A438; page 110, rule 1): none until the server first gives it, then the
/// last one it gave, so that the offer names it at once as the R opens
/// again. [AnywherePriceAsk.ask] asks it again, as the R opens.
final anywherePriceProvider =
    NotifierProvider<AnywherePriceAsk, AnywherePrice?>(AnywherePriceAsk.new);

class AnywherePriceAsk extends Notifier<AnywherePrice?> {
  Future<void>? _asking;

  @override
  AnywherePrice? build() => null;

  /// Asks the server for the price, unless an ask is under way: one that
  /// gives none, or fails, as with Ruddr's cloud out of reach or a server
  /// from before A438, leaves the last.
  void ask() => _asking ??= _ask().whenComplete(() => _asking = null);

  Future<void> _ask() async {
    try {
      final price = await ref.read(backendProvider).anywherePrice();
      if (ref.mounted && price != null) state = price;
    } on Object {
      // No price: the offer stands without one (page 110, rule 1).
    }
  }
}

/// The plans the app names (payments.md, *What the plan allows*), by the
/// word the server gives.
const _plans = {'desk': 'Desk', 'anywhere': 'Anywhere'};

/// The plan [plan], the server's word, as the R's head names it (design page
/// 79, rule 6): a plan the app knows capitalised, as "Anywhere", and one it
/// doesn't, which the cloud added since, as it comes (SPEC §12.1).
String planName(String plan) => _plans[plan] ?? plan;

/// The R's menu, rising from it at the bar's right end (design page 79,
/// rules 1 to 8; payments.md, *Nothing on the desk waits on a sign-in*),
/// as where this machine stands with its account has it:
///
/// - signed out (#r-out), "Not signed in", that Ruddr on your machines
///   needs no account, the offer of Anywhere ([OfferCard]; page 110,
///   #r-out), and Sign in, which asks the server for a sign-in and opens
///   your browser at its link; a sign-in the server refuses says why in its
///   words, in the warning's ink, in place of the head's last line, until
///   Sign in is clicked again;
/// - signing in (#r-wait), the link your browser opened, to copy, when it
///   ends, its mark turning, and Cancel, which brings Sign in back; and so
///   on from the offer's Start or Renew, once you're in too, until your
///   account holds a plan, Cancel or the wait's end (A438; page 110, rule
///   2), which brings the offer back;
/// - once a link ran out unfinished (#r-ended), when it ended, the offer,
///   and Sign in again;
/// - signed in (#r-in), your plan and your account ([_Yours]), with the
///   offer in Manage your plan's place while your account holds none, or
///   over it, to renew, once your plan ended (page 110, #r-in and
///   #r-ended).
///
/// Keys, with its key, stands in a group of its own above each one's last
/// item, and opens Keys' sheet ([onKeys]; small-r2/p4 B, A394).
///
/// It turns from one to the next in place, the next fading in over the
/// last, which only fades, while its height glides from the last's to the
/// next's ([SwapInPlace]; motion.md), and turns into your account by itself
/// once you're in, and into your plan once it holds.
///
/// Pair a phone stands under each one's head, signed in or out, on every
/// plan or none, where this PC reads its network (design page 84,
/// #desk-menu, rule 1; [onPair]).
class AccountMenu extends HookConsumerWidget {
  const AccountMenu({
    super.key,
    required this.close,
    this.onPair,
    required this.onKeys,
    required this.onFeedback,
    this.onStar,
  });

  final VoidCallback close;

  /// What Keys does: opens Keys' sheet, as Ctrl+/ does.
  final VoidCallback onKeys;

  /// What Send feedback does: opens its form (feedback.md, *Where it
  /// starts*; A403).
  final VoidCallback onFeedback;

  /// What Star Ruddr does: stars it, as the ask's card does (stars.md).
  /// The row shows while the server asks and you haven't starred it.
  final VoidCallback? onStar;

  /// What Pair a phone does: none where nothing reads this PC's network,
  /// which leaves it out.
  final VoidCallback? onPair;

  /// How wide it stands (the page's `.si-menu`).
  static const width = 300.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider).value;
    final asked = ref.watch(signInAskProvider);
    final starred = ref.watch(
      starAskProvider.select((ask) => ask.value?.starred ?? true),
    );
    final onStar = starred ? null : this.onStar;
    // The wait for a checkout ends at its end, the offer coming back.
    final now = useTime(ref.watch(clockProvider), (_) => asked.checkout?.until);
    final checkout = switch (asked.checkout) {
      final checkout? when now.isBefore(checkout.until) => checkout,
      _ => null,
    };
    final Widget face = switch ((account, asked.ended)) {
      (final SignedIn account, _)
          when checkout != null && offerOf(account) != null =>
        _Waits(
          key: const ValueKey(SigningIn),
          link: checkout.link,
          endsAt: checkout.until,
          onPair: onPair,
          onKeys: onKeys,
          onFeedback: onFeedback,
          onStar: onStar,
        ),
      (final SignedIn account, _) => _Yours(
        key: ValueKey((SignedIn, offerOf(account))),
        account: account,
        close: close,
        onPair: onPair,
        onKeys: onKeys,
        onFeedback: onFeedback,
        onStar: onStar,
      ),
      (final SigningIn signingIn, _) => _Waits(
        key: const ValueKey(SigningIn),
        link: signingIn.link,
        endsAt: signingIn.endsAt,
        onPair: onPair,
        onKeys: onKeys,
        onFeedback: onFeedback,
        onStar: onStar,
      ),
      (_, final ended?) => _SignIn(
        key: const ValueKey(#ended),
        ended: ended,
        refused: null,
        onPair: onPair,
        onKeys: onKeys,
        onFeedback: onFeedback,
        onStar: onStar,
      ),
      _ => _SignIn(
        key: const ValueKey(SignedOut),
        ended: null,
        refused: asked.refused,
        onPair: onPair,
        onKeys: onKeys,
        onFeedback: onFeedback,
        onStar: onStar,
      ),
    };
    return MenuPanel(
      width: width,
      children: [SwapInPlace(child: face)],
    );
  }
}

/// The R's menu's head (the page's `.si-mh`): its [title], then its [line]
/// muted, or in the warning's ink where it [warns], then [more].
class _Head extends StatelessWidget {
  const _Head(this.title, {this.line, this.warns = false, this.more});

  final String title;
  final String? line;
  final bool warns;
  final Widget? more;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final line = this.line;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: FontSizes.m,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          if (line != null)
            Text(
              line,
              style: TextStyle(
                fontSize: FontSizes.s,
                color: warns ? palette.levelWarn : palette.ink3,
              ),
            ),
          ?more,
        ],
      ),
    );
  }
}

/// Signed out (#r-out): "Not signed in", that Ruddr on your machines needs
/// no account (page 110, #r-out), or, in that line's place, the server's
/// words for why it refused the last, [refused]; the offer, whose Start
/// signs in for Anywhere's checkout, each month; and Sign in, for whoever
/// holds Anywhere already (page 110, rule 3). Once a link ran out
/// unfinished (#r-ended), when it [ended], that nothing changed, the
/// offer, and Sign in again.
class _SignIn extends ConsumerWidget {
  const _SignIn({
    super.key,
    required this.ended,
    required this.refused,
    required this.onPair,
    required this.onKeys,
    required this.onFeedback,
    required this.onStar,
  });

  final DateTime? ended;
  final String? refused;
  final VoidCallback? onPair;
  final VoidCallback onKeys;
  final VoidCallback onFeedback;
  final VoidCallback? onStar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ended = this.ended;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ended == null
            ? _Head(
                'Not signed in',
                line: refused ?? 'Ruddr on your machines needs no account',
                warns: refused != null,
              )
            : _Head(
                'The link ended at ${hourLabel(ended)}',
                line: "You weren't signed in, and nothing changed",
              ),
        ..._pairItem(context, onPair),
        const MenuDivider(),
        OfferCard(
          onStart: () => ref
              .read(signInAskProvider.notifier)
              .ask(checkout: PlanCycle.monthly),
        ),
        ..._keysItem(onKeys, onFeedback, onStar),
        const MenuDivider(),
        MenuItem(
          glyph: Glyphs.external,
          label: ended == null ? 'Sign in' : 'Sign in again',
          trailing: const _Site('ruddr.sh'),
          onTap: () => ref.read(signInAskProvider.notifier).ask(),
        ),
      ],
    );
  }
}

/// Signing in (#r-wait), or waiting for a checkout's plan (A438): the
/// [link] your browser opened, to copy, when it [endsAt], its mark turning,
/// and Cancel.
class _Waits extends ConsumerWidget {
  const _Waits({
    super.key,
    required this.link,
    required this.endsAt,
    required this.onPair,
    required this.onKeys,
    required this.onFeedback,
    required this.onStar,
  });

  final String link;
  final DateTime endsAt;
  final VoidCallback? onPair;
  final VoidCallback onKeys;
  final VoidCallback onFeedback;
  final VoidCallback? onStar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Head(
          'Finish in your browser',
          line: "Ruddr continues automatically once you're in",
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
          child: CopyWell(link, label: 'Copy link'),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
          child: Row(
            spacing: 6,
            children: [
              TurningRing(size: 12, ring: palette.line2, lead: palette.ink2),
              Text(
                'The link works until ${hourLabel(endsAt)}',
                style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
              ),
            ],
          ),
        ),
        ..._pairItem(context, onPair),
        ..._keysItem(onKeys, onFeedback, onStar),
        const MenuDivider(),
        MenuItem(
          glyph: Glyphs.x,
          label: 'Cancel',
          onTap: () => ref.read(signInAskProvider.notifier).cancel(),
        ),
      ],
    );
  }
}

/// Signed in (#r-in; the payments page's #paying, rules 2 and 4): its head
/// names the plan your account holds once it's read, as it may have
/// changed on the site since the server last asked, else the plan the
/// server gives, else "Signed in" while it gives none (the coordinator on
/// A286, round 1, 2); then the email its account signed up
/// with; under them, once the plan your account holds is read, what it
/// says of it ([planLines]), which opens in as it comes. Then Manage your
/// plan, or Update card in its place while the card is declined, which
/// opens your plan's page in your browser ([openPlanPage]); and Sign out,
/// which the server does even when Ruddr's cloud can't be reached, and the
/// menu offers Sign in again, Ruddr going on as it was.
///
/// While your account holds no plan, its head reads "Signed in" over your
/// email, and the offer takes Manage your plan's place, since there's none
/// to manage, its Start opening Anywhere's checkout each month; once your
/// plan ended, the offer stands over Manage your plan, its Renew opening
/// the checkout each cycle the plan had (page 110, rules 4 and 5; A438).
class _Yours extends ConsumerWidget {
  const _Yours({
    super.key,
    required this.account,
    required this.close,
    required this.onPair,
    required this.onKeys,
    required this.onFeedback,
    required this.onStar,
  });

  final SignedIn account;
  final VoidCallback close;
  final VoidCallback? onPair;
  final VoidCallback onKeys;
  final VoidCallback onFeedback;
  final VoidCallback? onStar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final SignedIn(:plan, :email, :held) = account;
    final offer = offerOf(account);
    final now = ref.watch(clockProvider).now();
    final lines = held == null ? const <String>[] : planLines(held, now);
    final ask = ref.read(signInAskProvider.notifier);
    final manage = MenuItem(
      glyph: Glyphs.external,
      label: held?.status == PlanStatus.pastDue
          ? 'Update card'
          : 'Manage your plan',
      trailing: const _Site('ruddr.sh'),
      onTap: () {
        close();
        openPlanPage(ref);
      },
    );
    final muted = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(
          switch ((offer, held, plan)) {
            (_?, _, _) => 'Signed in',
            (null, final held?, _) => planName(held.plan.name),
            (null, null, final plan?) => planName(plan),
            (null, null, null) => 'Signed in',
          },
          line: email,
          more: Fold(
            child: offer != null || lines.isEmpty
                ? null
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      for (final line in lines) Text(line, style: muted),
                    ],
                  ),
          ),
        ),
        ..._pairItem(context, onPair),
        const MenuDivider(),
        ...switch (offer) {
          Offer.start => [
            OfferCard(onStart: () => ask.checkout(PlanCycle.monthly)),
          ],
          Offer.renew => [
            OfferCard(
              ended: lines.single,
              onStart: () => ask.checkout(held?.cycle ?? PlanCycle.monthly),
            ),
            const MenuDivider(),
            manage,
          ],
          null => [manage],
        },
        ..._keysItem(onKeys, onFeedback, onStar),
        const MenuDivider(),
        MenuItem(
          glyph: Glyphs.exit,
          label: 'Sign out',
          onTap: () {
            close();
            ref.read(backendProvider).signOut().ignore();
          },
        ),
      ],
    );
  }
}

/// The offer of Anywhere in the R's menu (A438; page 110's `.of-card`, rules
/// 1, 2, 4 and 5; payments.md, *Starting*), on the menu's well: Anywhere,
/// its price by the month as ruddr.sh sells it, which fades in at the end
/// of its line as the server gives it, nothing else moving, and stands
/// away while none came ([anywherePriceProvider]); one line of what it
/// is; and its button, the menu's one gold one, across it, which opens
/// ruddr.sh ([onStart]): Start 7 days free, or Renew once a plan [ended],
/// its line then saying so, its day with it, and what your phone still
/// reaches.
class OfferCard extends ConsumerWidget {
  const OfferCard({super.key, this.ended, required this.onStart});

  /// What the menu says of a plan that ended ([planLines]), such as "It
  /// ended on Dec 20", which the card offers to renew; none where your
  /// account never held one.
  final String? ended;

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final thisPc = ref.watch(thisPcProvider);
    final price = switch (ref.watch(anywherePriceProvider)) {
      (:final amount, :final currency) => switch (moneyLabel(
        amount,
        currency,
      )) {
        final money? => '$money${perCycle(PlanCycle.monthly)}',
        null => null,
      },
      null => null,
    };
    return Container(
      margin: const EdgeInsets.fromLTRB(2, 4, 2, 3),
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: palette.well,
        // A card's corner, 2 in from the menu's items' sides.
        borderRadius: BorderRadius.circular(Radii.inside(Radii.card, 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  'Anywhere',
                  style: TextStyle(
                    fontSize: FontSizes.m,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
              CrossFade(
                alignment: Alignment.centerRight,
                child: Text(
                  price ?? '',
                  key: ValueKey(price),
                  style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
                ),
              ),
            ],
          ),
          Text(
            switch (ended) {
              null =>
                'Your phone reaches $thisPc from any network, with a push '
                    'for what waits on you.',
              final ended =>
                '$ended. Your phone still reaches $thisPc on your '
                    'Wi-Fi or Tailscale.',
            },
            style: TextStyle(
              fontSize: FontSizes.s,
              height: 1.45,
              color: palette.ink2,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Button(
              label: ended == null ? 'Start 7 days free' : 'Renew',
              after: Glyphs.external,
              look: ButtonLook.primary,
              small: true,
              across: true,
              onPressed: onStart,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pair a phone, past a line under the menu's head, "on this Wi-Fi" at its
/// end (design page 84, #desk-menu): none where [onPair] is none.
List<Widget> _pairItem(BuildContext context, VoidCallback? onPair) => [
  if (onPair != null) ...[
    const MenuDivider(),
    MenuItem(
      glyph: Glyphs.phone,
      label: 'Pair a phone',
      trailing: Text(
        'on this Wi-Fi',
        style: TextStyle(
          fontSize: FontSizes.xs,
          color: Palette.of(context).ink3,
        ),
      ),
      onTap: onPair,
    ),
  ],
];

/// Keys, past a line, with its key at its end (design page 97 v4, *Keys*,
/// state ra), which opens Keys' sheet ([onKeys]); and Send feedback under
/// it, in its group (design page 77, *send-menu* and *send-out*), which
/// opens its form ([onFeedback]); and Star Ruddr under it, in its group,
/// while there's [onStar] (the stars page's `#menu`), its star in ink.
List<Widget> _keysItem(
  VoidCallback onKeys,
  VoidCallback onFeedback,
  VoidCallback? onStar,
) => [
  const MenuDivider(),
  MenuItem(
    glyph: Glyphs.keys,
    label: 'Keys',
    keys: Keys.showKeys,
    onTap: onKeys,
  ),
  MenuItem(glyph: Glyphs.feedback, label: AnswerSheet.title, onTap: onFeedback),
  if (onStar != null)
    MenuItem(
      glyph: Glyphs.star,
      label: starRuddrLabel,
      trailing: const _Site('GitHub'),
      onTap: onStar,
    ),
];

/// Star Ruddr's words behind the R.
const starRuddrLabel = 'Star Ruddr';

/// Where Sign in, Manage your plan and Star Ruddr open, beside their words,
/// as a menu item's key stands (`.menu-i .k`): the site, ruddr.sh, or
/// GitHub.
class _Site extends StatelessWidget {
  const _Site(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 12),
    child: Text(
      name,
      style: TextStyle(fontSize: FontSizes.xs, color: Palette.of(context).ink3),
    ),
  );
}

const _same = Object();
