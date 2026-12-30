part of 'page_field.dart';

// The row over the phone's keyboard while you type in a page (docs.md, *You type
// into the page*; design page 151's `.kbt`; A762): what that keyboard lacks, undo and
// redo, bold and italic, a list's item out and in, and the arrow that puts it away.
// In a table, out and in go to the cell before and the next. Each does what its key
// does on the desktop.

/// What the row's keys can do where the caret is.
typedef PageKeysNow = ({
  bool undoes,
  bool redoes,
  bool marks,
  bool isInTable,
  bool outs,
  bool ins,
});

/// What [PageKeysRow] asks of the page you type in ([PageField.keys]): what each key
/// can do there now, null while you type in none.
final class PageTypingKeys extends ValueNotifier<PageKeysNow?> {
  PageTypingKeys() : super(null);

  _PageFieldState? _field;

  var _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void undo() => _field?.undo();
  void redo() => _field?.redo();
  void mark({required bool bold}) =>
      _field?._do(() => _field?._typing.mark(bold: bold));
  void tab({required bool back}) =>
      _field?._do(() => _field?._typing.tab(back: back));

  /// Puts the keyboard away, and the row with it; a touch of the page brings both
  /// back.
  void putAway() => _field?.widget.focus.unfocus();
}

class PageKeysRow extends StatelessWidget {
  const PageKeysRow({super.key, required this.keys});

  final PageTypingKeys keys;

  /// How tall it stands (`.kbt`).
  static const height = 43.0;

  /// How large its glyphs are, and what parts them, a point wide.
  static const _glyph = 17.0;
  static const _line = 19.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: palette.surface,
        border: PixelBorder.of(context, top: BorderSide(color: palette.line)),
      ),
      child: ValueListenableBuilder(
        valueListenable: keys,
        builder: (context, now, _) {
          Widget key(
            String label,
            Widget Function(Color ink) face,
            VoidCallback does, {
            required bool can,
          }) => Expanded(
            child: _RowKey(label: label, face: face, onTap: can ? does : null),
          );
          Widget glyph(GlyphData glyph, Color ink) =>
              Glyph(glyph, size: _glyph, color: ink);
          // Its key's name says it: the letter, heard after it, is none.
          Widget letter(String letter, TextStyle style) => ExcludeSemantics(
            child: Text(
              letter,
              textScaler: TextScaler.noScaling,
              // Both on the app's own line, whatever each one's type asks for.
              strutStyle: const StrutStyle(
                fontFamily: Fonts.ui,
                fontSize: 16,
                height: 1,
                forceStrutHeight: true,
              ),
              style: style,
            ),
          );
          final parts = SizedBox(
            width: 1,
            height: _line,
            child: ColoredBox(color: palette.line2),
          );
          final isInTable = now?.isInTable ?? false;
          return Row(
            children: [
              key(
                'Undo',
                (ink) => glyph(Glyphs.undo, ink),
                keys.undo,
                can: now?.undoes ?? false,
              ),
              key(
                'Redo',
                (ink) => glyph(Glyphs.redo, ink),
                keys.redo,
                can: now?.redoes ?? false,
              ),
              parts,
              key(
                'Bold',
                (ink) => letter(
                  'B',
                  TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                () => keys.mark(bold: true),
                can: now?.marks ?? false,
              ),
              key(
                'Italic',
                (ink) => letter(
                  'I',
                  TextStyle(
                    fontFamily: Fonts.read,
                    fontSize: 17,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w500,
                    color: ink,
                  ),
                ),
                () => keys.mark(bold: false),
                can: now?.marks ?? false,
              ),
              parts,
              key(
                isInTable ? 'Previous cell' : 'Move out',
                (ink) => glyph(Glyphs.moveOut, ink),
                () => keys.tab(back: true),
                can: now?.outs ?? false,
              ),
              key(
                isInTable ? 'Next cell' : 'Move in',
                (ink) => glyph(Glyphs.moveIn, ink),
                () => keys.tab(back: false),
                can: now?.ins ?? false,
              ),
              parts,
              key(
                'Hide the keyboard',
                (ink) => glyph(Glyphs.chevronDown, ink),
                keys.putAway,
                can: true,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One of the row's keys: faint while it can do nothing where the caret is.
class _RowKey extends StatelessWidget {
  const _RowKey({required this.label, required this.face, required this.onTap});

  final String label;
  final Widget Function(Color ink) face;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Control(
      label: label,
      tip: label,
      tipOnPhone: true,
      onTap: onTap,
      opaque: true,
      on: onTap == null,
      builder: (context, look, _) => SizedBox(
        height: PageKeysRow.height,
        child: Center(
          child: face(Color.lerp(palette.ink2, palette.ink4, look.on)!),
        ),
      ),
    );
  }
}

/// The page you type in on the phone, [child], over its keyboard, with the row
/// between the two ([PageKeysRow]), which comes and goes with the keyboard as it
/// moves. Whatever the keyboard leaves, as a phone's on its side does, the page's head
/// gives its room first ([GivesBoxAll], told in [givesAll]), so that a line of the page
/// is in sight over the row.
class PageOverKeyboard extends StatefulWidget {
  const PageOverKeyboard({
    super.key,
    required this.keys,
    required this.givesAll,
    required this.child,
  });

  /// What it's typed with; null where nothing is typed in it on a keyboard of the
  /// phone's: [child] has all the room.
  final PageTypingKeys? keys;
  final ValueNotifier<bool>? givesAll;
  final Widget child;

  @override
  State<PageOverKeyboard> createState() => _PageOverKeyboardState();
}

class _PageOverKeyboardState extends State<PageOverKeyboard> with GivesBoxAll {
  @override
  ValueNotifier<bool>? get toldGivesAll => widget.givesAll;

  @override
  bool get writes => widget.keys?.value != null;

  @override
  bool get givesHere => true;

  /// How much of the page is seen at the least before its head goes: a few lines of
  /// it, so that you read what you type in.
  static const _least = 96.0;
  static const _line = 40.0;

  bool _laid(ScrollMetricsNotification told) {
    if (told.depth == 0) {
      boxShort(told.metrics.viewportDimension < _least);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final keys = widget.keys;
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return ListenableBuilder(
      listenable: Listenable.merge([keys]),
      builder: (context, page) {
        final up = keys?.value == null ? 0.0 : inset;
        return LeastHeight(
          // A line of the page over the row, whatever the keyboard leaves.
          least: up == 0 ? 0 : _line + PageKeysRow.height + up,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: page!),
              // Out of the keyboard's top as it rises, and back under it.
              SizedBox(
                height: math.min(up, PageKeysRow.height),
                child: up == 0 || keys == null
                    ? null
                    : ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topCenter,
                          minHeight: PageKeysRow.height,
                          maxHeight: PageKeysRow.height,
                          child: PageKeysRow(keys: keys),
                        ),
                      ),
              ),
              SizedBox(height: up),
            ],
          ),
        );
      },
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: _laid,
        child: widget.child,
      ),
    );
  }
}
