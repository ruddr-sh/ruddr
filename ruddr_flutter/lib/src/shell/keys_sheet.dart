import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/key_layout.dart';
import '../widgets/popover.dart';
import '../widgets/tip.dart' show keyName;
import '../widgets/wheel_glide.dart';
import 'whats_new.dart' show WhatsNewSheet, WindowSheetHead;
import 'window_keys.dart';

// Keys (navigation.md, *Ctrl+/ opens Keys*; small-r2/p2 A, p4 B; design
// page 97 v4, *Keys*): every key the app has, by where it works, in
// Changes' frame over the window, which Ctrl+/ opens wherever the focus is
// and Keys in the R's menu opens too; on the phone, with a keyboard attached,
// as the phone's sheet, those that work there (A660).

/// Asks Keys' sheet to open, at once, as Ctrl+/ and Keys in the R's menu
/// do ([KeysDoor]).
final keysAsksProvider = Provider<PopoverAsks>((ref) {
  final asks = PopoverAsks();
  ref.onDispose(asks.dispose);
  return asks;
});

/// Where Keys' sheet opens from, which shows nothing itself: one sheet over
/// the window, as Changes', which comes down from the window's top and goes
/// back up, closing on Esc, its × or a click outside it. The sheet takes the
/// keys each time it opens, as its popover tells it, an opening during its
/// close included, which finds the sheet still there: so Escape closes it
/// from wherever they were, a terminal's included, whose program would
/// take Escape as its own. Its popover gives them back each time it closes.
class KeysDoor extends HookConsumerWidget {
  const KeysDoor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keys = useFocusNode(debugLabel: 'Keys');
    return Popover(
      sheetWidth: KeysSheet.width,
      asks: ref.watch(keysAsksProvider),
      onOpen: (open) {
        if (open) keys.requestFocus();
      },
      anchor: (context, toggle) => const SizedBox.shrink(),
      panel: (context, close) => KeysSheet(keys: keys, onClose: close),
    );
  }
}

/// Keys' sheet (design page 97's `.ky`), in Changes' frame and widths: its
/// head says how it opens, then each line of the keys that work in this window
/// ([keyLinesIn]), its words and its keys, under its place's head, Anywhere and
/// In a chat on the left, In a page and In a review on the right, or in one
/// column in the phone's frame without the room of a tablet's (A660). Taller
/// than the window leaves it, it scrolls. It holds [keys], which its door has
/// take the keys as it opens ([KeysDoor]), and names each by the keyboard you
/// type on ([KeyLayout.now]).
class KeysSheet extends HookConsumerWidget {
  const KeysSheet({super.key, required this.keys, required this.onClose});

  /// Its width on the desktop, its line around it, as Changes'.
  static const width = WhatsNewSheet.width;

  final FocusNode keys;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    useValueListenable(KeyLayout.now);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final lines = keyLinesIn(
      onPhone: ref.watch(onPhoneProvider),
      phoneFrame: phone,
    );
    Widget column(List<KeysPlace> places) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          for (final place in places)
            if ([
                  for (final line in lines)
                    if (line.place == place) line,
                ]
                case final lines when lines.isNotEmpty)
              KeysGroup(place: place, lines: lines),
        ],
      ),
    );
    final sheet = SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 12),
      // Its head and rows stand their words 12 px further in, at the
      // phone's 20, as Changes' do (L128).
      phoneSides: SheetSizes.side - 12,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: WindowSheetHead(
              title: 'Keys',
              about: ['${keyName(Keys.showKeys)} opens them anywhere'],
              onClose: onClose,
            ),
          ),
          Flexible(
            child: GlideScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 28,
                children: phone && !FormFactorScope.roomyOf(context)
                    ? [column(KeysPlace.values)]
                    : [
                        column(const [KeysPlace.anywhere, KeysPlace.chat]),
                        column(const [KeysPlace.page, KeysPlace.review]),
                      ],
              ),
            ),
          ),
        ],
      ),
    );
    return Focus(focusNode: keys, child: sheet);
  }
}

/// A place's group on Keys' sheet (`.ky-g`): its head, then its [lines],
/// each its words, then its keys at the row's end, fainter, as Changes'
/// rows end in "server".
class KeysGroup extends StatelessWidget {
  const KeysGroup({super.key, required this.place, required this.lines});

  final KeysPlace place;
  final List<KeyLine> lines;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text(
            place.head.toUpperCase(),
            style: TextStyle(
              fontSize: FontSizes.xs,
              fontWeight: FontWeight.w600,
              height: Fonts.height,
              letterSpacing: .04 * FontSizes.xs,
              color: palette.ink3,
            ),
          ),
        ),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: 12,
              children: [
                Expanded(
                  child: Text(
                    line.words,
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      height: Fonts.height,
                      color: palette.ink,
                    ),
                  ),
                ),
                Text(
                  line.named,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: FontSizes.s,
                    height: Fonts.height,
                    color: palette.ink3,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
