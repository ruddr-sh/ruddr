import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/account.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/turning.dart';
import '../widgets/view_swap.dart';
import 'feedback.dart' show AnswerSheet;
import 'message_text.dart' show launchLinkProvider;
import 'plan.dart';
import 'star_ask.dart' show starAskProvider;
import 'time.dart';
import 'window_keys.dart' show Keys;

/// Where this machine stands with its Ruddr account (S418; payments.md,
/// *Signing in and the plan*), as the server's watch tells it: none until
/// its first reading.
final accountProvider = StreamProvider<Account>(
  (ref) => ref.watch(backendProvider).watchAccount(),
);

/// Where Sign in stands as you clicked it: [asking] from the click until
/// your browser opens at the link the server made, or Cancel is clicked;
/// [refused], the server's words for why it refused the last, until Sign in
/// is clicked again; and [ended], when the last sign-in's link ran out
/// unfinished, until Sign in again is clicked or Ruddr is signed in.
typedef SignInAsked = ({bool asking, String? refused, DateTime? ended});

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
          state = (asking: state.asking, refused: state.refused, ended: null);
        // Its link ran out unfinished, at its end (design page 79, rule 5).
        case (SigningIn(:final endsAt), SignedOut()) when !cancelled:
          state = (asking: state.asking, refused: state.refused, ended: endsAt);
        case _:
          break;
      }
    });
    return (asking: false, refused: null, ended: null);
  }

  /// Asks the server for a sign-in and opens your browser at its link,
  /// unless Cancel was clicked before the server answered. A click while
  /// one is asked asks nothing more, so its link opens once. The link's end
  /// that the menu said goes as it's clicked (the coordinator on A299, 3).
  Future<void> ask() async {
    if (state.asking) return;
    final asking = _asking = Object();
    state = (asking: true, refused: null, ended: null);
    final backend = ref.read(backendProvider);
    final open = ref.read(launchLinkProvider);
    try {
      final link = await backend.signIn();
      // Cancelled as the server answered: it opens nothing.
      if (!identical(_asking, asking)) return;
      await open(Uri.parse(link), mode: LaunchMode.externalApplication);
    } on Refused catch (refusal) {
      if (ref.mounted && identical(_asking, asking)) {
        _asking = null;
        state = (asking: false, refused: refusal.reason, ended: null);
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
      state = (asking: false, refused: null, ended: state.ended);
    }
  }

  /// Asks the server to cancel the sign-in under way, as Cancel does: the
  /// menu offers Sign in again, with nothing to say of it, and the sign-in
  /// asked opens nothing as the server answers it. One the server couldn't
  /// take goes on, its link's end said as it comes.
  Future<void> cancel() async {
    _cancelled = true;
    if (_asking != null) {
      _asking = null;
      state = (asking: false, refused: state.refused, ended: state.ended);
    }
    try {
      await ref.read(backendProvider).cancelSignIn();
    } on Object {
      // The server out of reach, which the bar's foot says.
      _cancelled = false;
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
/// - signed out (#r-out), "Not signed in", and Sign in, which asks the
///   server for a sign-in and opens your browser at its link; a sign-in
///   the server refuses says why in its words, in the warning's ink, in
///   place of the head's last line, until Sign in is clicked again;
/// - signing in (#r-wait), the link your browser opened, to copy, when it
///   ends, its mark turning, and Cancel, which brings Sign in back;
/// - once a link ran out unfinished (#r-ended), when it ended, and Sign in
///   again;
/// - signed in (#r-in), your plan and your account ([_Yours]).
///
/// Keys, with its key, stands in a group of its own above each one's last
/// item, and opens Keys' sheet ([onKeys]; small-r2/p4 B, A394).
///
/// It turns from one to the next in place, the next fading in over the
/// last, which only fades, while its height glides from the last's to the
/// next's ([SwapInPlace]; motion.md), and turns into your account by itself
/// once you're in.
///
/// Pair a phone stands under each one's head, signed in or out, on every
/// plan or none, where this PC reads its network (design page 84,
/// #desk-menu, rule 1; [onPair]).
class AccountMenu extends ConsumerWidget {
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
    final Widget face = switch ((account, asked.ended)) {
      (final SignedIn account, _) => _Yours(
        key: const ValueKey(SignedIn),
        account: account,
        close: close,
        onPair: onPair,
        onKeys: onKeys,
        onFeedback: onFeedback,
        onStar: onStar,
      ),
      (final SigningIn signingIn, _) => _Waits(
        key: const ValueKey(SigningIn),
        signingIn: signingIn,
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

/// Signed out (#r-out): "Not signed in", what signing in brings, and Sign
/// in, for Anywhere; or, in that line's place, the server's words for why
/// it refused the last, [refused]. Once a link ran out unfinished
/// (#r-ended), when it [ended], that nothing changed, and Sign in again.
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
                line: refused ?? 'Anywhere and its pushes come with signing in',
                warns: refused != null,
              )
            : _Head(
                'The link ended at ${hourLabel(ended)}',
                line: "You weren't signed in, and nothing changed",
              ),
        ..._pairItem(context, onPair),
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

/// Signing in (#r-wait): the link your browser opened, to copy, when it
/// ends, its mark turning, and Cancel.
class _Waits extends ConsumerWidget {
  const _Waits({
    super.key,
    required this.signingIn,
    required this.onPair,
    required this.onKeys,
    required this.onFeedback,
    required this.onStar,
  });

  final SigningIn signingIn;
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
          line: "Ruddr goes on by itself once you're in",
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
          child: _Link(signingIn.link),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
          child: Row(
            spacing: 6,
            children: [
              TurningRing(size: 12, ring: palette.line2, lead: palette.ink2),
              Text(
                'The link works until ${hourLabel(signingIn.endsAt)}',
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

/// The link a sign-in opened (the page's `.si-link`), cut short where it's
/// longer than its well, with Copy link, which puts it on the clipboard.
class _Link extends StatelessWidget {
  const _Link(this.link);

  final String link;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 3, 3, 3),
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(Radii.control(30)),
      ),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              link,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 11.5,
                color: palette.ink2,
              ),
            ),
          ),
          Button(
            label: 'Copy link',
            glyph: Glyphs.copy,
            look: ButtonLook.ghost,
            small: true,
            onPressed: () =>
                Clipboard.setData(ClipboardData(text: link)).ignore(),
          ),
        ],
      ),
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
    final now = ref.watch(clockProvider).now();
    final lines = held == null ? const <String>[] : planLines(held, now);
    final muted = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(
          switch ((held, plan)) {
            (final held?, _) => planName(held.plan.name),
            (null, final plan?) => planName(plan),
            (null, null) => 'Signed in',
          },
          line: email,
          more: Fold(
            child: lines.isEmpty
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
        MenuItem(
          glyph: Glyphs.external,
          label: held?.status == PlanStatus.pastDue
              ? 'Update card'
              : 'Manage your plan',
          trailing: const _Site('ruddr.sh'),
          onTap: () {
            close();
            openPlanPage(ref);
          },
        ),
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
