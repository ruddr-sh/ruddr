import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/account.dart';
import '../phone/phone_shell.dart' show PhoneShell;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/cross_fade.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/system_bars.dart';
import '../widgets/turning.dart';
import '../widgets/zoom.dart';
import 'input_while_shown.dart' show InputGate;
import 'message_text.dart' show launchLinkProvider;
import 'plan.dart';
import 'status_bar.dart' show StatusBar;
import 'time.dart';
import 'window_bar.dart';
import 'window_frame.dart';

/// Where this machine stands with its Ruddr account (S418; payments.md,
/// *Signing in and the pass*), as the server's watch tells it: none until
/// its first reading.
final accountProvider = StreamProvider<Account>(
  (ref) => ref.watch(backendProvider).watchAccount(),
);

/// Whether the sign-in takes the window (sign-in/p1 C; payments.md,
/// *Signed in, or asked to sign in*): while the account reads signed out or
/// signing in. Before its first reading, as with the server out of reach at
/// the start, and with a stage the app doesn't know, the shell shows as it
/// does signed in, so that a newer server never locks an older app out.
final signInShowsProvider = Provider<bool>(
  (ref) => switch (ref.watch(accountProvider).value) {
    SignedOut() || SigningIn() => true,
    SignedIn() || AccountUnknown() || null => false,
  },
);

/// Where Sign in stands as you clicked it: [asking] from the click until
/// your browser opens at the link the server made; [refused], the server's
/// words for why it refused the last, until Sign in is clicked again.
typedef SignInAsked = ({bool asking, String? refused});

/// Sign in as you click it ([SignIn]): kept apart from what draws it, so
/// that a sign-in asked goes on as the window changes its shape meanwhile.
final signInAskProvider = NotifierProvider<SignInAsk, SignInAsked>(
  SignInAsk.new,
);

class SignInAsk extends Notifier<SignInAsked> {
  @override
  SignInAsked build() => (asking: false, refused: null);

  /// Asks the server for a sign-in and opens your browser at its link. A
  /// click while one is asked asks nothing more, so its link opens once.
  Future<void> ask() async {
    if (state.asking) return;
    state = (asking: true, refused: null);
    final backend = ref.read(backendProvider);
    final open = ref.read(launchLinkProvider);
    try {
      final link = await backend.signIn();
      await open(Uri.parse(link), mode: LaunchMode.externalApplication);
    } on Refused catch (refusal) {
      if (ref.mounted) state = (asking: false, refused: refusal.reason);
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
    if (ref.mounted) state = (asking: false, refused: null);
  }
}

/// The plans the app names (payments.md, *What the plan allows*), by the
/// word their pass gives.
const _plans = {'desk': 'Desk', 'anywhere': 'Anywhere'};

/// The plan [plan], a pass's word, as the R's head names it (design page
/// 79, rule 6): a plan the app knows capitalised, as "Anywhere", and one it
/// doesn't, which the cloud added since, as it comes (SPEC §12.1).
String planName(String plan) => _plans[plan] ?? plan;

/// The sign-in, which holds the window while Ruddr is signed out (design
/// page 79, #r-gate and #r-gwait; rules 10 to 13), on the desktop and the
/// phone alike: the mark, "Sign in to go on", and Sign in, which asks the
/// server for a sign-in and opens your browser at its link. While it's
/// under way, it waits with the link to copy and when it ends, its mark
/// turning, until the server's watch reads signed in, and the shell shows;
/// Cancel, or a link that ends, brings the sign-in back. A sign-in the
/// server refuses says why in its words, in the warning's ink, in place of
/// its last line, until Sign in is clicked again.
class SignIn extends ConsumerWidget {
  const SignIn({super.key});

  /// How wide it stands at the most (the page's `.si-wel`).
  static const width = 420.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider).value;
    final refused = ref.watch(
      signInAskProvider.select((asked) => asked.refused),
    );

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: width),
          // The wait comes in place of the sign-in, and goes again as a
          // small change of state does (motion.md).
          child: CrossFade(
            alignment: Alignment.topCenter,
            child: switch (account) {
              SigningIn() => _Waits(
                key: const ValueKey(SigningIn),
                signingIn: account,
              ),
              _ => _SignInAsked(
                key: const ValueKey(SignedOut),
                refused: refused,
                onSignIn: () => ref.read(signInAskProvider.notifier).ask(),
              ),
            },
          ),
        ),
      ),
    );
  }
}

/// The sign-in's face (the page's `.si-wel`): the mark, its title, its
/// words, then [children], each 10 apart.
class _Face extends StatelessWidget {
  const _Face({
    required this.title,
    required this.words,
    required this.children,
  });

  final String title;
  final String words;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        Glyph(
          Glyphs.mark,
          size: 44,
          color: palette.ink,
          ground: palette.page,
          accent: palette.page,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
        ),
        Text(
          words,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: FontSizes.l, color: palette.ink2),
        ),
        ...children,
      ],
    );
  }
}

/// Signed out (#r-gate): Sign in, and under it how it signs you in, or why
/// the server refused it ([refused]).
class _SignInAsked extends StatelessWidget {
  const _SignInAsked({
    super.key,
    required this.refused,
    required this.onSignIn,
  });

  final String? refused;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final refused = this.refused;
    return _Face(
      title: 'Sign in to go on',
      words: 'Your chats, pages and agents are here, as you left them.',
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Button(
            label: 'Sign in',
            glyph: Glyphs.external,
            look: ButtonLook.primary,
            onPressed: onSignIn,
          ),
        ),
        Text(
          refused ??
              'Your browser opens on ruddr.sh, where an email code signs you '
                  'in.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: FontSizes.s,
            color: refused == null ? palette.ink3 : palette.levelWarn,
          ),
        ),
      ],
    );
  }
}

/// Signing in (#r-gwait): the link your browser opened, to copy, when it
/// ends, its mark turning, and Cancel.
class _Waits extends ConsumerWidget {
  const _Waits({super.key, required this.signingIn});

  final SigningIn signingIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    return _Face(
      title: 'Finish in your browser',
      words: "Ruddr goes on by itself once you're in.",
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _Link(signingIn.link),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            TurningRing(size: 12, ring: palette.line2, lead: palette.ink2),
            Text(
              'The link works until ${hourLabel(signingIn.endsAt)}',
              style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
            ),
          ],
        ),
        Button(
          label: 'Cancel',
          look: ButtonLook.ghost,
          onPressed: () => ref.read(backendProvider).cancelSignIn().ignore(),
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

/// The window, or the sign-in in its whole place while Ruddr is signed out
/// (sign-in/p1 C; payments.md, *Signed in, or asked to sign in*; design
/// page 79, rules 10 and 11). [app] is all the app draws, its calls, its
/// menus and what opens over its screens among it: it goes as the sign-in
/// comes, and comes again as the sign-in goes, as you left it, since what
/// it shows is kept apart from it, the open chat, its place in its thread
/// and its draft among them. The two cross over motion's medium time
/// (motion.md, *Another view fades in*), at once under reduced motion. From
/// the moment the account turns, the one that goes takes no key, click or
/// tap, a press under way in it comes to nothing ([InputGate]), and nothing
/// in it moves; the sign-in takes the keyboard as it comes, from a page's
/// view too, whose own keys, clicks and links go no further while it
/// shows (`page_life.dart`).
class AccountGate extends HookConsumerWidget {
  const AccountGate({super.key, required this.app});

  final Widget app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signInShows = ref.watch(signInShowsProvider);
    final duration = Motion.of(context).medium;
    // 0 shows the app, 1 the sign-in.
    final crossing = useAnimationController(
      duration: duration,
      initialValue: signInShows ? 1 : 0,
    );
    // Its time as motion has it now, reduced motion's none among it, before
    // the crossing that comes with this build starts.
    crossing.duration = duration;
    useValueChanged<bool, void>(signInShows, (_, _) {
      signInShows ? crossing.forward() : crossing.reverse();
    });
    final shown = useMemoized(
      () => CurvedAnimation(
        parent: crossing,
        curve: Motion.curve,
        reverseCurve: Motion.reverseCurve,
      ),
      [crossing],
    );
    // Each is drawn from the moment it starts to come until it has gone
    // whole.
    final (atApp, atSignIn) = useListenableSelector(
      crossing,
      () => (crossing.value == 0, crossing.value == 1),
    );
    final appShows = !signInShows || !atSignIn;
    final signInDrawn = signInShows || !atApp;
    // Each takes input only while it's the one that shows, closed at once as
    // the account turns, before the frame the crossing starts in.
    final appInput = useMemoized(() => InputGate(open: !signInShows));
    final signInInput = useMemoized(() => InputGate(open: signInShows));
    useEffect(
      () => () {
        appInput.dispose();
        signInInput.dispose();
      },
      const [],
    );
    void turned(bool signInShows) {
      appInput.open = !signInShows;
      signInInput.open = signInShows;
    }

    // The sign-in takes the keyboard as it comes, from a page's view too,
    // which holds the platform's own focus once clicked: the window takes
    // it back, so that nothing you type reaches a page.
    final signInKeys = useFocusNode(debugLabel: 'Sign-in', skipTraversal: true);
    turned(signInShows);
    ref.listen(signInShowsProvider, (_, signInShows) {
      turned(signInShows);
      if (signInShows) signInKeys.requestFocus();
    });
    return Stack(
      fit: StackFit.expand,
      children: [
        if (appShows)
          _Crossing(
            key: const ValueKey(AccountGate),
            goes: signInShows,
            input: appInput,
            opacity: ReverseAnimation(shown),
            child: app,
          ),
        if (signInDrawn)
          _Crossing(
            key: const ValueKey(SignIn),
            goes: !signInShows,
            input: signInInput,
            opacity: shown,
            child: Focus(
              focusNode: signInKeys,
              includeSemantics: false,
              child: const SignInWindow(),
            ),
          ),
      ],
    );
  }
}

/// One of [AccountGate]'s two, at [opacity], behind its [input]'s gate:
/// while it [goes], no screen reader reads it, and nothing in it moves.
class _Crossing extends StatelessWidget {
  const _Crossing({
    super.key,
    required this.goes,
    required this.input,
    required this.opacity,
    required this.child,
  });

  final bool goes;
  final InputGate input;
  final Animation<double> opacity;
  final Widget child;

  @override
  Widget build(BuildContext context) => input.guard(
    ExcludeSemantics(
      excluding: goes,
      child: TickerMode(
        enabled: !goes,
        child: FadeTransition(opacity: opacity, child: child),
      ),
    ),
  );
}

/// The sign-in in the window's whole place (#r-gate), on the page's ground.
/// On the desktop, the window's buttons stand in its corner over a band
/// that moves the window, as the window's top rows do, and the status bar
/// under it holds only its figures ([StatusBar.figuresOnly]), but in a
/// window narrowed to the phone's frame, which has no status bar. On
/// Android, whatever its screen's size, it stands alone between Android's
/// bars, with no foot (the coordinator on A285, 5). Where the phone's frame
/// draws, it takes the zoom of the phone's screens.
class SignInWindow extends ConsumerWidget {
  const SignInWindow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final android = ref.watch(onPhoneProvider);
    final frame = android ? null : ref.watch(windowFrameProvider);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return SystemBars(
      child: DefaultTextStyle(
        style: Theme.of(context).textTheme.bodyMedium!,
        // What floats over it, as a tip, floats in a layer of its own: the
        // app's goes with the app.
        child: Overlay.wrap(
          child: BetweenBars(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      phone
                          ? const Zoom(factor: PhoneShell.zoom, child: SignIn())
                          : const SignIn(),
                      if (frame != null)
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height:
                              WindowButtons.size.height /
                              Zoom.factorOf(context),
                          child: WindowDrag(
                            child: Align(
                              alignment: Alignment.topRight,
                              child: WindowButtons(frame: frame),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (!android && !phone)
                  const RepaintBoundary(child: StatusBar(figuresOnly: true)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The R's menu, rising from it at the bar's right end (page 79's #r-in,
/// rules 6 to 8; the payments page's #paying, rules 2 and 4): its head
/// names the plan your account holds once it's read, as it may have
/// changed on the site since the pass was signed, else the plan the pass
/// gives, else "Signed in" while the machine holds no pass yet (the
/// coordinator on A286, round 1, 2); then the email its account
/// signed up with; under them, once the plan your account holds is read,
/// what it says of it ([planLines]), which opens in as it comes. Then
/// Manage your plan, or Update card in its place while the card is
/// declined, which opens your plan's page in your browser
/// ([openPlanPage]); and Sign out, which the server does even when Ruddr's
/// cloud can't be reached, and the sign-in takes the window. The R asks
/// the server to read the plan again each time it opens it.
class AccountMenu extends ConsumerWidget {
  const AccountMenu({super.key, required this.close});

  final VoidCallback close;

  /// How wide it stands (the page's `.si-menu`).
  static const width = 300.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final account = ref.watch(accountProvider).value;
    final (head, email, held) = switch (account) {
      SignedIn(:final plan, :final email, :final held) => (
        switch ((held, plan)) {
          (final held?, _) => planName(held.plan.name),
          (null, final plan?) => planName(plan),
          (null, null) => 'Signed in',
        },
        email,
        held,
      ),
      _ => ('Signed in', null, null),
    };
    final now = ref.watch(clockProvider).now();
    final lines = held == null ? const <String>[] : planLines(held, now);
    final muted = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    return MenuPanel(
      width: width,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                head,
                style: TextStyle(
                  fontSize: FontSizes.m,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              if (email != null) Text(email, style: muted),
              Fold(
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
            ],
          ),
        ),
        const MenuDivider(),
        MenuItem(
          glyph: Glyphs.external,
          label: held?.status == PlanStatus.pastDue
              ? 'Update card'
              : 'Manage your plan',
          trailing: const _Site(),
          onTap: () {
            close();
            openPlanPage(ref);
          },
        ),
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

/// Where Manage your plan opens, beside its words, as a menu item's key
/// stands (`.menu-i .k`): the site, ruddr.sh.
class _Site extends StatelessWidget {
  const _Site();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 12),
    child: Text(
      'ruddr.sh',
      style: TextStyle(fontSize: FontSizes.xs, color: Palette.of(context).ink3),
    ),
  );
}
