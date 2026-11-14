import 'dart:async';

import 'package:flutter/material.dart'
    show InputDecoration, Material, MaterialType, TextField, Tooltip;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_pixels.dart';
import 'decisions_state.dart';
import 'message_text.dart';
import 'page_web.dart';
import 'side_panel.dart';

/// A web page by its address under the side panel's Pages (decisions.md,
/// *Any page by its address*; L52), as a chat's artifact line or a link
/// opens it: a browser on purpose (the shell page's `d-artifacts`), its bar
/// back, forward and reload, each off while it can't, the address in its
/// field, and Open in your browser; under it, the site's own page, its
/// title in it, laid out at the width the panel rests at, docked or given
/// the window, as a page is (L45, L46). None of a page's own: no notes,
/// Threads, versions or Seen, and no layer of the app's in it. Its links go
/// on in it, and where they take it is kept, for Reopen to hand over. Once
/// the site can't go back, its Back goes to the chat's pages (L62).
class WebPagePane extends ConsumerStatefulWidget {
  const WebPagePane({
    super.key,
    required this.url,
    required this.expanded,
    this.kept = true,
    this.onPages,
  });

  /// Where it goes: where it opens, then where its links take it.
  final Uri url;

  /// Whether it has the whole window.
  final bool expanded;

  /// Whether where its links take it is kept as the panel's: not as it
  /// leaves, closed or fading out with the panel of a view the chat area
  /// left (A60), when the panel that shows is another's.
  final bool kept;

  /// Back to the chat's pages, which its bar's Back goes to once the site
  /// can't go back, its tip saying so; null for none, its Back off then.
  final VoidCallback? onPages;

  @override
  ConsumerState<WebPagePane> createState() => _WebPagePaneState();
}

class _WebPagePaneState extends ConsumerState<WebPagePane> {
  late final SiteSurface _surface;
  late final StreamSubscription<SiteAt> _heard;
  final _address = TextEditingController();
  final _typing = FocusNode(debugLabel: 'The web page address');

  /// Where it is, as it last told or as it was last sent, and whether it
  /// can go back and forward from there.
  late Uri _at;
  var _canBack = false;
  var _canForward = false;

  @override
  void initState() {
    super.initState();
    _surface = ref.read(pageWebProvider).site();
    _heard = _surface.events.listen(_went);
    // Left without Enter, the field shows where the page is again.
    _typing.addListener(() {
      if (!_typing.hasFocus) _address.text = addressShownOf(_at);
    });
    _load(widget.url);
  }

  @override
  void didUpdateWidget(WebPagePane oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Opened again elsewhere, it goes there; where its own links took it
    // stays.
    if (widget.url != _at) _load(widget.url);
  }

  void _load(Uri url) {
    _at = url;
    if (!_typing.hasFocus) _address.text = addressShownOf(url);
    _quietly(_surface.load(url), 'while loading a web page');
  }

  void _went(SiteAt at) {
    if (!mounted) return;
    setState(() {
      _at = at.url;
      _canBack = at.canBack;
      _canForward = at.canForward;
    });
    if (!_typing.hasFocus) _address.text = addressShownOf(at.url);
    if (widget.kept) ref.read(sidePanelProvider.notifier).webAt(at.url);
  }

  /// Goes to the address typed in the field, on Enter; one that names no
  /// page on the web puts the shown one back.
  void _goTyped() {
    final typed = typedAddressOf(_address.text);
    _typing.unfocus();
    if (typed == null) {
      _address.text = addressShownOf(_at);
    } else if (typed == _at) {
      _quietly(_surface.reload(), 'while loading a web page again');
    } else {
      _load(typed);
    }
  }

  /// Puts the shown address back in the field, on Escape.
  void _putBack() {
    _address.text = addressShownOf(_at);
    _typing.unfocus();
  }

  void _openOutside() => _quietly(
    ref.read(launchLinkProvider)(_at, mode: LaunchMode.externalApplication),
    'while opening a web page in the browser',
  );

  static void _quietly(Future<void> done, String doing) => unawaited(
    done.catchError(
      (Object error, StackTrace stack) => FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription(doing),
        ),
      ),
    ),
  );

  @override
  void dispose() {
    unawaited(_heard.cancel());
    _surface.dispose();
    _address.dispose();
    _typing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final expanded = widget.expanded;
    return ColoredBox(
      color: palette.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BrowserBar(
            address: _address,
            typing: _typing,
            // Saying where it goes (navigation.md, *‹ goes up one level*;
            // A79).
            back: _canBack || widget.onPages == null ? 'Back' : 'Back to Pages',
            onBack: _canBack
                ? () => _quietly(_surface.back(), 'while going back')
                : widget.onPages,
            onForward: _canForward
                ? () => _quietly(_surface.forward(), 'while going forward')
                : null,
            onReload: () =>
                _quietly(_surface.reload(), 'while loading a web page again'),
            onGo: _goTyped,
            onPutBack: _putBack,
            onOutside: _openOutside,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, room) {
                // Laid out at the width the panel rests at, docked or given
                // the window, from the start of its motion, which uncovers
                // it (L45, L46).
                final widths = PanelWidths.of(context);
                final width = expanded
                    ? widths?.whole ?? room.maxWidth
                    : widths?.docked ?? room.maxWidth;
                return ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: width,
                    maxWidth: width,
                    child: Semantics(
                      container: true,
                      label: 'The web page',
                      child: _surface.build(context),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// [url] as the address field shows it: whole, but for `https://`.
String addressShownOf(Uri url) {
  final whole = '$url';
  return whole.startsWith('https://') ? whole.substring(8) : whole;
}

/// The page on the web [typed] names, as the address field takes it: over
/// https when it names no scheme; null for none.
Uri? typedAddressOf(String typed) {
  final address = typed.trim();
  if (address.isEmpty) return null;
  return webAddressOf(address.contains('://') ? address : 'https://$address');
}

/// The web page's bar (the shell page's `.browserbar`): Back, Forward and
/// Reload, each an icon button with its tip, off while it can't, Back
/// saying where it goes; the address in its field (`.addr`), which goes to
/// an address typed into it on Enter, as Escape puts the shown one back;
/// then Open in your browser (`#i-pop`).
class _BrowserBar extends StatelessWidget {
  const _BrowserBar({
    required this.address,
    required this.typing,
    required this.back,
    required this.onBack,
    required this.onForward,
    required this.onReload,
    required this.onGo,
    required this.onPutBack,
    required this.onOutside,
  });

  final TextEditingController address;
  final FocusNode typing;

  /// Where Back goes, for its tip and screen readers: back on the site, or
  /// to the chat's pages.
  final String back;

  final VoidCallback? onBack;
  final VoidCallback? onForward;
  final VoidCallback onReload;
  final VoidCallback onGo;
  final VoidCallback onPutBack;
  final VoidCallback onOutside;

  static const outside = 'Open in your browser';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    Widget button(GlyphData glyph, String label, VoidCallback? onPressed) =>
        Tooltip(
          message: label,
          child: IconButtonGhost(
            glyph: glyph,
            label: label,
            onPressed: onPressed,
          ),
        );
    return PanelBar(
      height: 40,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: palette.surface,
          border: PixelBorder.of(
            context,
            bottom: BorderSide(color: palette.line),
          ),
        ),
        child: Row(
          spacing: 2,
          children: [
            button(Glyphs.back, back, onBack),
            button(Glyphs.forward, 'Forward', onForward),
            button(Glyphs.reload, 'Reload', onReload),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _AddressField(
                  address: address,
                  typing: typing,
                  onGo: onGo,
                  onPutBack: onPutBack,
                ),
              ),
            ),
            button(Glyphs.pop, outside, onOutside),
          ],
        ),
      ),
    );
  }
}

/// The address in its field (the shell page's `.addr`): a pill on the
/// page's ground, set in the mono type, which takes what you type.
class _AddressField extends StatelessWidget {
  const _AddressField({
    required this.address,
    required this.typing,
    required this.onGo,
    required this.onPutBack,
  });

  final TextEditingController address;
  final FocusNode typing;
  final VoidCallback onGo;
  final VoidCallback onPutBack;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final pill = BorderRadius.circular(999);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onPutBack},
      child: Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(color: palette.page, borderRadius: pill),
        foregroundDecoration: BoxDecoration(
          borderRadius: pill,
          border: PixelBorder.allOf(context, color: palette.line),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: TextField(
            controller: address,
            focusNode: typing,
            maxLines: 1,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.go,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => onGo(),
            cursorColor: palette.ink2,
            style: TextStyle(
              fontFamily: Fonts.mono,
              fontSize: FontSizes.s,
              height: 1.2,
              color: palette.ink2,
            ),
            decoration: const InputDecoration.collapsed(
              hintText: null,
            ).copyWith(isDense: true),
          ),
        ),
      ),
    );
  }
}
