import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/star.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/toast.dart';
import '../widgets/view_swap.dart';
import '../widgets/whole_pixels.dart';
import 'message_text.dart' show launchLinkProvider;
import 'needs_you.dart' show chatWaitsProvider;

/// Ruddr's page on GitHub, which a star opens where the server can't give
/// it (stars.md).
final ruddrOnGitHub = Uri.parse('https://github.com/ruddr-sh/ruddr');

/// A new post on X with only @ruddr_sh in it, the words yours (stars/p2).
final postOnX = Uri.parse('https://x.com/intent/post?text=%40ruddr_sh%20');

/// How long you've typed, clicked and scrolled nothing, with nothing
/// waiting on you, before the card asks (stars/p1 A).
const starQuiet = Duration(seconds: 30);

/// How long the card thanks you, while the pointer isn't on it.
const starThanksStays = Duration(seconds: 20);

/// Whether the server asks you for a star, as it tells it (S642); null
/// where it asks nothing.
final starAskProvider = StreamProvider<StarAsk?>(
  (ref) => ref.watch(backendProvider).watchStarAsk(),
);

/// Whether nothing waits on you: no agent's stop, no Allow?, no decision
/// (shell.md, *Needs you is what blocks*).
final nothingWaitsProvider = Provider<bool>(
  (ref) => ref.watch(
    chatWaitsProvider.select(
      (all) => all.values.every((waits) => waits.gold == 0),
    ),
  ),
);

/// What the card at the foot of Chats shows: nothing, its ask, or its
/// thanks after a star.
enum StarCardFace { none, asks, thanks }

/// Where the card stands: its [face], and whether a star it asked for is
/// on its way, its button faded meanwhile.
@immutable
final class StarCard {
  const StarCard({this.face = StarCardFace.none, this.starring = false});

  final StarCardFace face;
  final bool starring;

  @override
  bool operator ==(Object other) =>
      other is StarCard && other.face == face && other.starring == starring;

  @override
  int get hashCode => Object.hash(face, starring);
}

/// The card that asks you once for a star on GitHub (stars.md, *The app
/// asks once*), on the desktop alone: the phone never asks, and neither
/// does a server that tells no ask, as the demo's.
final starCardProvider = NotifierProvider<StarCardNotifier, StarCard>(
  StarCardNotifier.new,
);

class StarCardNotifier extends Notifier<StarCard> {
  @override
  StarCard build() {
    // It goes when the server stops asking, as a star given elsewhere
    // makes it, and when something comes to need you: it shows again by
    // its rule once you've answered ([quiet]).
    ref.listen(starAskProvider, (_, next) {
      if (!(next.value?.asks ?? false)) _leaveAsk();
    });
    ref.listen(nothingWaitsProvider, (_, nothing) {
      if (!nothing) _leaveAsk();
    });
    return const StarCard();
  }

  /// You've typed, clicked and scrolled nothing for [starQuiet], with
  /// nothing waiting on you: the card asks, where the server does.
  void quiet() {
    if (state.face != StarCardFace.none) return;
    if (!(ref.read(starAskProvider).value?.asks ?? false)) return;
    if (!ref.read(nothingWaitsProvider)) return;
    state = const StarCard(face: StarCardFace.asks);
  }

  /// Stars Ruddr, by the card's button or Star Ruddr behind the R: the
  /// card thanks you once GitHub took it. With no login here, or a star
  /// GitHub refuses, Ruddr's page on GitHub opens, and the ask goes for
  /// good. One that can't reach the server leaves the card as it was.
  Future<void> star() async {
    if (state.starring) return;
    if (ref.read(starAskProvider).value?.login == null) return _toGitHub();
    state = StarCard(face: state.face, starring: true);
    final StarOutcome outcome;
    try {
      outcome = await ref.read(backendProvider).star();
    } on Object {
      if (ref.mounted) state = StarCard(face: state.face);
      return;
    }
    if (!ref.mounted) return;
    if (outcome == StarOutcome.starred) {
      state = const StarCard(face: StarCardFace.thanks);
    } else {
      await _toGitHub();
    }
  }

  /// Its ✕: the ask goes for good, which the server keeps; the thanks goes.
  void close() {
    if (state.face == StarCardFace.asks) {
      ref.read(backendProvider).closeStar().ignore();
    }
    state = const StarCard();
  }

  /// Its thanks has stood its time.
  void thanked() {
    if (state.face == StarCardFace.thanks) state = const StarCard();
  }

  void _leaveAsk() {
    if (state.face == StarCardFace.asks && !state.starring) {
      state = const StarCard();
    }
  }

  Future<void> _toGitHub() async {
    state = const StarCard();
    ref.read(backendProvider).closeStar().ignore();
    await ref.read(launchLinkProvider)(
      ruddrOnGitHub,
      mode: LaunchMode.externalApplication,
    );
  }
}

/// The card at the foot of Chats (the stars page's `.sk-card`), where the
/// list gives it its room and covers nothing: it grows from the foot and
/// folds back into it, the list's rows keeping their places (motion.md).
/// It asks once the server does, nothing waits on you, and you've typed,
/// clicked and scrolled nothing for [starQuiet], the count starting again
/// at each key, click or scroll and as the last thing that needed you
/// goes. The desktop's alone.
class StarFoot extends HookConsumerWidget {
  const StarFoot({super.key, this.shows = true});

  /// Whether Chats shows, at whose foot it stands: it folds away as
  /// Projects comes, and counts no quiet there.
  final bool shows;

  /// The room between the list and the card.
  static const gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The phone's own layout has no rail to stand in; a phone or a tablet
    // at a desktop's size has it, and never asks either (stars.md).
    final desktop = shows && !ref.watch(onPhoneProvider);
    final card = ref.watch(starCardProvider);
    final asks = ref.watch(
      starAskProvider.select((ask) => ask.value?.asks ?? false),
    );
    final nothingWaits = ref.watch(nothingWaitsProvider);
    final notifier = ref.read(starCardProvider.notifier);
    _useQuiet(
      desktop && asks && nothingWaits && card.face == StarCardFace.none,
      notifier.quiet,
    );
    return RestsOnFoot(
      child: Fold(
        fades: true,
        child: !desktop || card.face == StarCardFace.none
            ? null
            : Padding(
                padding: const EdgeInsets.only(top: gap),
                child: StarCardView(card: card),
              ),
      ),
    );
  }
}

/// Calls [onQuiet] once [starQuiet] has passed with no key, click or scroll
/// while [counts]; each one starts the count again.
void _useQuiet(bool counts, VoidCallback onQuiet) {
  final latest = useRef(onQuiet)..value = onQuiet;
  useEffect(() {
    if (!counts) return null;
    Timer? count;
    void again() {
      count?.cancel();
      count = Timer(starQuiet, () => latest.value());
    }

    bool keyed(KeyEvent _) {
      again();
      return false;
    }

    void pointed(PointerEvent event) {
      if (event is PointerDownEvent ||
          event is PointerScrollEvent ||
          event is PointerPanZoomUpdateEvent) {
        again();
      }
    }

    again();
    HardwareKeyboard.instance.addHandler(keyed);
    GestureBinding.instance.pointerRouter.addGlobalRoute(pointed);
    return () {
      count?.cancel();
      HardwareKeyboard.instance.removeHandler(keyed);
      GestureBinding.instance.pointerRouter.removeGlobalRoute(pointed);
    };
  }, [counts]);
}

/// The card's face: its ask, "Would you star Ruddr?", with its button
/// naming the login the server names, or Star on GitHub with none; or its
/// thanks, "Thank you!", with Post on X, which stands [starThanksStays]
/// while the pointer isn't on it. Its ✕ at its top end, one face turning
/// into the other in place (motion.md).
class StarCardView extends ConsumerWidget {
  const StarCardView({super.key, required this.card});

  final StarCard card;

  static const askTitle = 'Would you star Ruddr?';
  static const askLine =
      "If it's useful to you, a star on GitHub helps other people find it.";
  static const thanksTitle = 'Thank you!';
  static const thanksLine =
      'If you feel like it, mention @ruddr_sh in a post on X for more '
      'people to find us!';
  static const postLabel = 'Post on X';
  static const noLoginLabel = 'Star on GitHub';
  static const closeLabel = 'Close';
  static const closeAskTip = "Don't ask again";

  /// Its button's words for [login], or with none.
  static String starLabel(String? login) =>
      login == null ? noLoginLabel : 'Star as $login';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final notifier = ref.read(starCardProvider.notifier);
    final login = ref.watch(starAskProvider.select((ask) => ask.value?.login));
    final thanks = card.face == StarCardFace.thanks;
    Widget face(String title, String line, Widget button) => Column(
      key: ValueKey(thanks),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 24),
          child: Text(
            title,
            style: TextStyle(
              fontSize: FontSizes.m,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
        ),
        Text(
          line,
          style: TextStyle(
            fontSize: FontSizes.s,
            height: 1.45,
            color: palette.ink2,
          ),
        ),
        Padding(padding: const EdgeInsets.only(top: 6), child: button),
      ],
    );
    final view = Semantics(
      container: true,
      label: thanks ? thanksTitle : askTitle,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
        decoration: BoxDecoration(
          color: palette.page,
          borderRadius: BorderRadius.circular(Radii.card),
          border: PixelBorder.allOf(context, color: palette.line),
        ),
        child: Stack(
          children: [
            SwapInPlace(
              child: thanks
                  ? face(
                      thanksTitle,
                      thanksLine,
                      Button(
                        label: postLabel,
                        after: Glyphs.external,
                        small: true,
                        onPressed: () => unawaited(
                          ref.read(launchLinkProvider)(
                            postOnX,
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                      ),
                    )
                  : face(
                      askTitle,
                      askLine,
                      Button(
                        label: starLabel(login),
                        glyph: Glyphs.star,
                        small: true,
                        onPressed: card.starring
                            ? null
                            : () => unawaited(notifier.star()),
                      ),
                    ),
            ),
            PositionedDirectional(
              top: -5,
              end: -6,
              child: IconButtonGhost(
                glyph: Glyphs.x,
                label: closeLabel,
                tip: thanks ? null : closeAskTip,
                color: palette.ink3,
                onPressed: notifier.close,
              ),
            ),
          ],
        ),
      ),
    );
    // One card for both faces, so that the ask turns into the thanks in
    // place: the thanks' time runs from when it comes, the pointer's rest
    // on the card kept from the click that starred (motion.md, *Toast*).
    return ToastStay(
      shown: null,
      runs: thanks,
      stays: starThanksStays,
      onGone: notifier.thanked,
      child: view,
    );
  }
}
