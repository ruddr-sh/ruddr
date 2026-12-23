import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../model/licence.dart';
import '../model/web_address.dart';
import '../phone/page_screen.dart' show FindBesideTitle;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/wheel_glide.dart';
import 'bar_panel.dart' show PanelBack;
import 'find_field.dart';
import 'list_groups.dart' show FoldChevron, ListButton;
import 'message_text.dart' show launchLinkProvider;
import 'on_its_way.dart';

// Licences (changelog.md, *Licences*; design page 107): what Ruddr is made
// with, by name, each part with its licence, behind Licences in Changes'
// head, in the same sheet.

/// What Ruddr is made with, read from Flutter's [LicenseRegistry] as
/// Licences first opens, and kept. The registry holds megabytes of text: it
/// is read in steps of [_step] at the most, a frame drawn between two when
/// one is due.
final licencesProvider = FutureProvider<List<LicencePart>>((ref) async {
  final parts = LicenceParts();
  final entries = await LicenseRegistry.licenses.toList();
  final read = Stopwatch()..start();
  for (final _ in parts.take(entries)) {
    if (read.elapsed < _step) continue;
    await SchedulerBinding.instance.scheduleTask(() {}, Priority.animation);
    read.reset();
  }
  return parts.all;
});

/// How long the registry is read at a time: a fourth of a frame, so that
/// what moves meanwhile keeps its frames.
const _step = Duration(milliseconds: 4);

/// The sizes Licences is drawn at: the desktop's, or the phone's, in its own
/// points (design page 107's `.fr-lic`, `.fr-pl`).
enum _Sizes {
  desktop(
    row: 30,
    inRow: 6,
    chevron: 14,
    name: FontSizes.s,
    small: FontSizes.xs,
    licence: 300,
    overCard: 2,
    underCard: 8,
  ),
  phone(
    row: 41,
    inRow: 7,
    chevron: 15,
    name: 14,
    small: 12,
    licence: 150,
    overCard: 0,
    underCard: 9,
  );

  const _Sizes({
    required this.row,
    required this.inRow,
    required this.chevron,
    required this.name,
    required this.small,
    required this.licence,
    required this.overCard,
    required this.underCard,
  });

  /// How tall a part's row is.
  final double row;

  /// The room at each end of a row, inside its ground.
  final double inRow;

  /// The room its chevron takes.
  final double chevron;

  /// The type of a part's name, and of its licence and its text.
  final double name;
  final double small;

  /// How wide a part's licence is at the most, its name taking the rest.
  final double licence;

  /// The room over the card of a part's text, and under it.
  final double overCard;
  final double underCard;

  static _Sizes of(BuildContext context) =>
      Popover.inSheet(context) ? phone : desktop;

  /// The room between a row's chevron and its name.
  static const gap = 8.0;

  /// How far in its text's card stands, under its name.
  double get inCard => inRow + chevron + gap;
}

/// The scroll of a view that stands beside another in the sheet [context] is
/// in, each with its own place: on the phone it hands the sheet a pull down
/// past its top, as [Popover.scrollOf]'s does.
ScrollController useSheetScroll(BuildContext context) {
  final wheel = useWheelGlideController();
  final moves = Popover.movesOf(context);
  final pull = useMemoized(() => moves == null ? null : SheetScroll(moves), [
    moves,
  ]);
  useEffect(() => pull?.dispose, [pull]);
  return pull ?? wheel;
}

/// Licences, in the sheet Changes is in: ‹ back to it ([onBack]), Find, by
/// name and by licence, and ✕ ([onClose]) at its head, and each part of what
/// Ruddr is made with under it, from A to Z. A click on one opens its text
/// in place, under its row, which stays where it stands, and closes the one
/// that was open.
class LicencesView extends HookConsumerWidget {
  const LicencesView({
    super.key,
    required this.scroll,
    required this.onBack,
    required this.onClose,
  });

  /// Its list's scroll ([useSheetScroll]), which the sheet's keys move.
  final ScrollController scroll;
  final VoidCallback onBack;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final sizes = _Sizes.of(context);
    final licences = ref.watch(licencesProvider);
    final find = useState('');
    final open = useState<String?>(null);
    // The row clicked last, which stays where it stands until Find changes
    // what's around it.
    final held = useState<Key?>(null);
    void look(String text) {
      find.value = text;
      held.value = null;
      if (scroll.hasClients) scroll.jumpTo(0);
    }

    void turn(LicencePart part) {
      held.value = _PartRow.keyOf(part);
      open.value = open.value == part.name ? null : part.name;
    }

    final all = licences.value ?? const <LicencePart>[];
    final found = useMemoized(
      () => [
        for (final part in all)
          if (findsIn(find.value, [part.name, part.licence])) part,
      ],
      [all, find.value],
    );
    final looks = find.value.trim().isNotEmpty;
    final opened = found.where((part) => part.name == open.value).firstOrNull;
    final pieces = useMemoized(
      () => opened == null ? const <_Piece>[] : _piecesOf(opened),
      [opened],
    );
    final title = Text(
      'Licences',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: phone ? SheetSizes.title : FontSizes.l,
        fontWeight: FontWeight.w600,
        height: Fonts.height,
        color: palette.ink,
      ),
    );
    Widget field({double? width}) => FindField(
      hint: 'Find',
      text: find.value,
      onChanged: look,
      found: looks ? found.length : null,
      maxWidth: width ?? FindField.width,
    );
    final head = Padding(
      padding: EdgeInsets.fromLTRB(phone ? 6 : 5, 0, 12, 10),
      child: Row(
        children: [
          PanelBack(label: 'Back to Changes', onPressed: onBack),
          SizedBox(width: phone ? 8 : 6),
          if (phone)
            Expanded(
              child: FindBesideTitle(
                title: title,
                find: field(),
                keepsWidth: true,
              ),
            )
          else ...[
            Expanded(child: title),
            // As tall as the head's buttons, so that its title stands where
            // Changes' does.
            Align(
              heightFactor: .8,
              child: SizedBox(
                width: _findWidth,
                child: field(width: _findWidth),
              ),
            ),
          ],
          SizedBox(width: phone ? 12 : 14),
          IconButtonGhost(
            glyph: Glyphs.x,
            label: 'Close',
            small: !phone,
            onPressed: onClose,
          ),
        ],
      ),
    );
    final wait = waitOf(
      licences,
      reading: 'Reading the licences',
      failed: "Couldn't read the licences",
      again: () => ref.invalidate(licencesProvider),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        head,
        Flexible(
          child: ConstrainedBox(
            // As tall as all of it takes, so that the sheet stands still as
            // it's read and as Find narrows it.
            constraints: BoxConstraints(
              minHeight: wait != null
                  ? double.infinity
                  : all.length * sizes.row + _underList,
            ),
            child: WaitsFor(
              wait: wait,
              expand: false,
              frame: (face) => SizedBox(height: double.infinity, child: face),
              builder: (context) => found.isEmpty
                  ? Padding(
                      padding: EdgeInsets.fromLTRB(
                        _sides + sizes.inRow,
                        6,
                        12,
                        6,
                      ),
                      child: Text(
                        'Nothing found',
                        style: TextStyle(
                          fontSize: sizes.name,
                          height: Fonts.height,
                          color: palette.ink3,
                        ),
                      ),
                    )
                  : GlideScrollView.slivers(
                      bars: BarsAt.both,
                      scrollbar: true,
                      // It takes the height of what it holds, up to the
                      // sheet's.
                      shrinkWrap: true,
                      controller: scroll,
                      padding: const EdgeInsets.fromLTRB(
                        _sides,
                        0,
                        _sides,
                        _underList,
                      ),
                      slivers: [
                        GlideList(
                          held: held.value,
                          extentOf: (key) =>
                              _PartRow.isKey(key) ? sizes.row : null,
                          children: [
                            for (final part in found) ...[
                              _PartRow(
                                key: _PartRow.keyOf(part),
                                part: part,
                                open: part == opened,
                                onTap: () => turn(part),
                              ),
                              if (part == opened) ...pieces,
                            ],
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }

  /// Find's width on the desktop.
  static const _findWidth = 190.0;

  /// The room at each side of the rows' ground, and under the last.
  static const _sides = 5.0;
  static const _underList = 4.0;
}

/// A part's row (`.fr-lr`): a chevron, which turns as its text opens under
/// it, its name, and its licence's at the row's end, none for one whose
/// texts name none.
class _PartRow extends StatelessWidget {
  const _PartRow({
    super.key,
    required this.part,
    required this.open,
    required this.onTap,
  });

  final LicencePart part;
  final bool open;
  final VoidCallback onTap;

  static Key keyOf(LicencePart part) => ValueKey(('part', part.name));

  static bool isKey(Key key) => key is ValueKey<(String, String)>;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sizes = _Sizes.of(context);
    final licence = part.licence;
    return ListButton.byKeyboard(
      label: licence.isEmpty ? part.name : '${part.name}, $licence',
      expanded: open,
      onTap: onTap,
      builder: (context, look) => Container(
        constraints: BoxConstraints(minHeight: sizes.row),
        padding: EdgeInsets.symmetric(horizontal: sizes.inRow),
        decoration: BoxDecoration(
          color: palette.hoverRaised.withValues(
            alpha: palette.hoverRaised.a * look.hover,
          ),
          borderRadius: BorderRadius.circular(Radii.control(sizes.row)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: sizes.chevron,
              child: Center(
                heightFactor: 1,
                child: FoldChevron(open: open, color: palette.ink3),
              ),
            ),
            const SizedBox(width: _Sizes.gap),
            Expanded(
              child: Text(
                part.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: sizes.name,
                  height: Fonts.height,
                  fontWeight: FontWeight.w500,
                  color: palette.ink,
                ),
              ),
            ),
            if (licence.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: sizes.licence),
                child: Padding(
                  padding: const EdgeInsets.only(left: _Sizes.gap),
                  child: Text(
                    licence,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: sizes.small,
                      height: Fonts.height,
                      color: palette.ink3,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The pieces a part's texts are drawn in, one under another in one card,
/// each a row of the list, so that only what shows of a text is built,
/// however long it is.
List<_Piece> _piecesOf(LicencePart part) {
  final pieces = <({List<LicenseParagraph> paragraphs, bool starts})>[];
  for (final text in part.texts) {
    var piece = <LicenseParagraph>[];
    var length = 0;
    var starts = true;
    for (final paragraph in text) {
      if (length > 0 && length + paragraph.text.length > _pieceLength) {
        pieces.add((paragraphs: piece, starts: starts));
        piece = [];
        length = 0;
        starts = false;
      }
      piece.add(paragraph);
      length += paragraph.text.length;
    }
    if (piece.isNotEmpty) pieces.add((paragraphs: piece, starts: starts));
  }
  return [
    for (final (index, (:paragraphs, :starts)) in pieces.indexed)
      _Piece(
        key: ValueKey(('text', part.name, index)),
        paragraphs: paragraphs,
        starts: starts,
        first: index == 0,
        last: index == pieces.length - 1,
      ),
  ];
}

/// How long a piece of a text is at the most, in characters, but one of a
/// single paragraph longer than that.
const _pieceLength = 1500;

/// A piece of a part's texts (`.fr-lt`): some [paragraphs] of one, in the
/// card they share, which the [first] opens and the [last] closes; one that
/// [starts] a text under another has a line over it.
class _Piece extends StatelessWidget {
  const _Piece({
    super.key,
    required this.paragraphs,
    required this.starts,
    required this.first,
    required this.last,
  });

  final List<LicenseParagraph> paragraphs;
  final bool starts;
  final bool first;
  final bool last;

  /// The room between two paragraphs, and inside the card, on its sides and
  /// over and under what it holds.
  static const _between = 8.0;
  static const _inside = EdgeInsets.symmetric(horizontal: 12, vertical: 10);

  /// How far in each step of a paragraph's indent stands.
  static const _indent = 12.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sizes = _Sizes.of(context);
    final style = TextStyle(
      fontSize: sizes.small,
      height: 1.5,
      color: palette.ink2,
    );
    final apart = starts && !first;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        sizes.inCard,
        first ? sizes.overCard : 0,
        sizes.inRow,
        last ? sizes.underCard : 0,
      ),
      child: CustomPaint(
        painter: _Card(
          ground: palette.page,
          line: palette.line,
          first: first,
          last: last,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            _inside.left,
            first ? _inside.top : (apart ? 0 : _between),
            _inside.right,
            last ? _inside.bottom : 0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (apart)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: _inside.top),
                  child: SizedBox(
                    height: 1,
                    child: ColoredBox(color: palette.line),
                  ),
                ),
              for (final (index, paragraph) in paragraphs.indexed)
                Padding(
                  padding: EdgeInsets.only(
                    top: index == 0 ? 0 : _between,
                    left: math.max(0, paragraph.indent) * _indent,
                  ),
                  child: _LinkedText(
                    paragraph.text,
                    style: style,
                    align: paragraph.indent == LicenseParagraph.centeredIndent
                        ? TextAlign.center
                        : TextAlign.start,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The card a part's texts stand in, a piece of it: its ground, and its line
/// inside it, rounded at its top on the [first] piece and at its foot on the
/// [last], and going on past any other's edge.
class _Card extends CustomPainter {
  const _Card({
    required this.ground,
    required this.line,
    required this.first,
    required this.last,
  });

  final Color ground;
  final Color line;
  final bool first;
  final bool last;

  @override
  void paint(Canvas canvas, Size size) {
    const past = 2 * Radii.card;
    canvas
      ..save()
      // Over the next piece's edge by a point, under what that one draws, so
      // that no gap shows between two that stand on parts of a pixel.
      ..clipRect(Rect.fromLTRB(0, 0, size.width, size.height + (last ? 0 : 1)));
    final card = RRect.fromLTRBR(
      0,
      first ? 0 : -past,
      size.width,
      last ? size.height : size.height + past,
      const Radius.circular(Radii.card),
    );
    canvas
      ..drawRRect(card, Paint()..color = ground)
      ..drawRRect(
        card.deflate(.5),
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Card oldDelegate) =>
      ground != oldDelegate.ground ||
      line != oldDelegate.line ||
      first != oldDelegate.first ||
      last != oldDelegate.last;
}

/// [text], each web address in it a link that opens in the browser.
class _LinkedText extends ConsumerStatefulWidget {
  const _LinkedText(this.text, {required this.style, required this.align});

  final String text;
  final TextStyle style;
  final TextAlign align;

  @override
  ConsumerState<_LinkedText> createState() => _LinkedTextState();
}

class _LinkedTextState extends ConsumerState<_LinkedText> {
  /// Its links, each with what a tap on it does.
  late var _links = _read();

  List<(WrittenAddress, TapGestureRecognizer)> _read() => [
    for (final link in webAddressesIn(widget.text))
      (
        link,
        TapGestureRecognizer()
          ..onTap = () => unawaited(
            ref.read(launchLinkProvider)(
              link.address,
              mode: LaunchMode.externalApplication,
            ),
          ),
      ),
  ];

  void _letGo() {
    for (final (_, tap) in _links) {
      tap.dispose();
    }
  }

  @override
  void didUpdateWidget(_LinkedText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text == widget.text) return;
    _letGo();
    _links = _read();
  }

  @override
  void dispose() {
    _letGo();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _LinkedText(:text, :style, :align) = widget;
    if (_links.isEmpty) return Text(text, style: style, textAlign: align);
    final linked = TextStyle(
      decoration: TextDecoration.underline,
      decorationColor: Palette.of(context).accent,
    );
    var from = 0;
    final spans = <TextSpan>[];
    for (final (link, tap) in _links) {
      spans
        ..add(TextSpan(text: text.substring(from, link.start)))
        ..add(
          TextSpan(
            text: text.substring(link.start, link.end),
            style: linked,
            recognizer: tap,
            mouseCursor: SystemMouseCursors.click,
          ),
        );
      from = link.end;
    }
    spans.add(TextSpan(text: text.substring(from)));
    return Text.rich(
      TextSpan(children: spans),
      style: style,
      textAlign: align,
    );
  }
}
