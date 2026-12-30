import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:mermaid_core/mermaid_core.dart' as mermaid;
import 'package:mermaid_flutter/mermaid_flutter.dart'
    show FlutterTextMeasurer, ScenePainter;

import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/cross_fade.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/wide_block.dart';

// A Mermaid block as its diagram, wherever words are read: a message, a decision
// and a note (decisions.md, *Embeds*; A346), and a Markdown page the app draws
// (docs.md, *You type into the page*; A764).

/// What a mermaid block reads as: its scene, or [why] it couldn't be drawn, in
/// the package's words.
final class DiagramRead {
  const DiagramRead._(this.scene, this.why);

  final mermaid.RenderScene? scene;
  final String? why;

  /// How big it stands, with the room around it on its ground ([room]), whole
  /// across, and as tall as in a place [across] wide, where a wider one scrolls;
  /// null for one that isn't drawn.
  Size? sizeIn(double across) => switch (scene) {
    final scene? => WideBlock.sizeOf(
      Size(scene.size.width, scene.size.height),
      across,
      padding: const EdgeInsets.all(room),
    ),
    null => null,
  };

  /// How much room a diagram has around it on its ground (`.ediag`).
  static const room = 10.0;

  /// What lays every diagram out, in the app's type, as mermaid.js 11 did.
  static const _mermaid = mermaid.Mermaid(
    measurer: FlutterTextMeasurer(),
    appearance: mermaid.MermaidAppearance.classic,
    layout: mermaid.MermaidLayout.dagre,
  );

  /// Those read last, by their words, their theme's brightness and their place:
  /// laying one out takes far longer than drawing it, and it's drawn, measured and
  /// scrolled back to many times.
  static final _read = <(String, Brightness, bool), DiagramRead>{};
  static const _kept = 48;

  /// [source], a mermaid block's words, in the palette of [brightness], for the
  /// page's ground, or with [onPage] off, your bubble's.
  static DiagramRead of(
    String source,
    Brightness brightness, {
    required bool onPage,
  }) {
    final from = (source, brightness, onPage);
    final kept = _read.remove(from) ?? _lay(source, brightness, onPage: onPage);
    if (_read.length >= _kept) _read.remove(_read.keys.first);
    return _read[from] = kept;
  }

  /// Whether [source] can be drawn on a page, in any palette.
  static bool draws(String source) {
    for (final brightness in Brightness.values) {
      if (_read[(source, brightness, true)] case final read?) {
        return read.scene != null;
      }
    }
    return of(source, Brightness.light, onPage: true).scene != null;
  }

  static DiagramRead _lay(
    String source,
    Brightness brightness, {
    required bool onPage,
  }) {
    final palette = brightness == Brightness.dark
        ? Palette.dark
        : Palette.light;
    final ground = codeGroundOf(palette, onPage: onPage);
    try {
      final scene = _mermaid.render(
        '$source${_appDirective(palette, brightness, ground)}',
      );
      // On its block's ground, with no canvas of its own.
      return DiagramRead._(
        mermaid.RenderScene(size: scene.size, nodes: scene.nodes),
        null,
      );
    } on Object catch (error) {
      return DiagramRead._(null, _whyNotDrawn(error));
    }
  }
}

/// A mermaid block drawn as its diagram (decisions.md, *Embeds*; A346), in
/// the app's palette and type, on a code block's ground with room around
/// it (the decisions page's `.ediag`), scrolling sideways when it is wider
/// than the room it has ([WideBlock]). Dagre lays out every
/// diagram, one whose words ask for ELK too (mermaid/p1 A), and the app's
/// palette colours every one, one whose words ask for a theme too
/// ([_appDirective]). One the package can't read draws [asCode], as it did
/// before diagrams drew, with why under it in one muted line.
///
/// It's laid out in the palette the theme stands at or turns to, again only
/// as its words, that palette or its place change: as the theme turns, it
/// cross-fades once to its drawing in the other ([CrossFade]), as every
/// colour does, at once with reduced motion, rather than laid out at each
/// step of the turn.
///
/// It lays out through mermaid_core and paints with mermaid_flutter's
/// [ScenePainter], the two pieces that package's own widget is made of: that
/// widget draws its error in the place of the diagram, inside whatever holds
/// it, where a block that can't be read draws outside the diagram's ground,
/// as the code block it then is.
class Diagram extends StatelessWidget {
  const Diagram({
    super.key,
    required this.source,
    required this.onPage,
    required this.asCode,
  });

  /// The diagram's words, as its block holds them.
  final String source;

  /// Whether it's on the page, where a block is as wide as what it holds,
  /// out to a whole pixel, rather than in your bubble, as wide as it.
  final bool onPage;

  /// The block drawn as its code.
  final Widget Function() asCode;

  @override
  Widget build(BuildContext context) {
    final read = DiagramRead.of(
      source,
      Theme.of(context).brightness,
      onPage: onPage,
    );
    if (read.why case final why?) {
      // Its code as wide as any code block where it is: as what it holds
      // on the page, as the bubble in yours.
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: onPage
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        spacing: DiagramWhy.over,
        children: [asCode(), DiagramWhy(why)],
      );
    }
    final drawn = DiagramDrawn(source: source, onPage: onPage);
    return onPage ? WholePixelWidth(child: drawn) : drawn;
  }
}

/// [why] a diagram wasn't drawn, in one muted line under its code.
class DiagramWhy extends StatelessWidget {
  const DiagramWhy(this.why, {super.key});

  final String why;

  /// The room over it, under the code.
  static const over = 4.0;

  static const _type = TextStyle(fontSize: FontSizes.xs);

  @override
  Widget build(BuildContext context) => Text(
    why,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: _type.copyWith(color: Palette.of(context).ink3),
  );
}

/// The diagram [source] reads as, on its ground, in the room it has; nothing of one
/// that can't be drawn ([DiagramRead.why]).
class DiagramDrawn extends StatelessWidget {
  const DiagramDrawn({super.key, required this.source, required this.onPage});

  final String source;
  final bool onPage;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final scene = DiagramRead.of(source, brightness, onPage: onPage).scene;
    if (scene == null) return const SizedBox.shrink();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: codeGroundOf(Palette.of(context), onPage: onPage),
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: WideBlock(
        padding: const EdgeInsets.all(DiagramRead.room),
        fills: !onPage,
        child: CrossFade(
          child: CustomPaint(
            key: ValueKey(brightness),
            painter: ScenePainter(scene),
            size: Size(scene.size.width, scene.size.height),
          ),
        ),
      ),
    );
  }
}

/// Why a diagram wasn't drawn, in the package's words: where in its words
/// it stopped reading them, and what it found there.
String _whyNotDrawn(Object? error) => switch (error) {
  mermaid.MermaidParseException(:final message, line: final line?) =>
    'Line $line: $message',
  mermaid.MermaidParseException(:final message) => message,
  UnsupportedError(:final message?) => message,
  _ => '$error',
};

/// A code block's ground in [palette]: the surface on the page, and the
/// page in your bubble.
Color codeGroundOf(Palette palette, {required bool onPage}) =>
    onPage ? palette.surface : palette.page;

/// What follows every diagram's words: mermaid's own directive, read last,
/// so that it outweighs the layout and the theme its words ask for, by its
/// front matter, its own directive or `flowchart-elk`. Dagre lays it out
/// (mermaid/p1 A), on mermaid's light or dark theme as [brightness] is, in
/// [palette]'s colours and the app's type, as the decisions page draws one
/// (`.ediag`): its boxes on the page's ground with a line around them, its
/// words in ink, its lines and arrows in ink 4, a line's label on the
/// diagram's [ground], and a group's box on the well with a lighter line,
/// its title in ink 2. A flowchart's line labels take its boxes' ink, as
/// mermaid draws both with the one text colour. What the page draws none
/// of, as a pie's slices, keeps mermaid's own light or dark colours.
///
/// A comment line comes first, closing a directive its words left open,
/// which would take this one in as its own end and be read as nothing.
String _appDirective(Palette palette, Brightness brightness, Color ground) {
  // CSS's `#rrggbbaa`.
  String css(Color colour) {
    final argb = colour.toARGB32();
    String hex(int byte) => byte.toRadixString(16).padLeft(2, '0');
    return '#${hex(argb >> 16 & 0xff)}${hex(argb >> 8 & 0xff)}'
        '${hex(argb & 0xff)}${hex(argb >> 24 & 0xff)}';
  }

  final config = jsonEncode({
    'layout': 'dagre',
    'theme': brightness == Brightness.dark ? 'dark' : 'default',
    'themeVariables': {
      'background': css(Colors.transparent),
      'primaryColor': css(palette.page),
      'mainBkg': css(palette.page),
      'primaryBorderColor': css(palette.line2),
      'nodeBorder': css(palette.line2),
      'primaryTextColor': css(palette.ink),
      'textColor': css(palette.ink),
      'titleColor': css(palette.ink2),
      'lineColor': css(palette.ink4),
      'arrowheadColor': css(palette.ink4),
      'edgeLabelBackground': css(ground),
      'clusterBkg': css(palette.well),
      'clusterBorder': css(palette.line),
      'fontFamily': Fonts.ui,
      'fontSize': FontSizes.s,
    },
  });
  return '\n%% }%%\n%%{init: $config}%%\n';
}
