import 'package:flutter/material.dart';

/// The colour tokens of `design/shell/app.css`, in its light and dark themes.
///
/// Each field mirrors the custom property of the same name (`--ink-3` is
/// [ink3]). The design pages' own pieces (the OS drawings, the pins and the
/// phone's bezel) stay on the pages.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.page,
    required this.surface,
    required this.hover,
    required this.hoverRaised,
    required this.well,
    required this.line,
    required this.line2,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.ink4,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.flash,
    required this.negative,
    required this.negativeSoft,
    required this.positive,
    required this.positiveSoft,
    required this.levelOk,
    required this.levelWarn,
    required this.levelBad,
    required this.kind1,
    required this.kind2,
    required this.kind3,
    required this.kind4,
    required this.me,
    required this.code,
    required this.scrim,
    required this.shadow1,
    required this.shadow2,
    required this.knob,
    required this.screenBg,
    required this.screenInk,
    required this.screenDim,
    required this.screenHi,
    required this.screenSel,
  });

  static final light = Palette(
    page: const Color(0xFFFFFFFF),
    surface: const Color(0xFFF4F4F6),
    hover: const Color(0xFFF4F4F6),
    hoverRaised: const Color(0xFFE8E8EB),
    well: const Color(0xFFEEEFF2),
    line: const Color.fromRGBO(25, 26, 30, .09),
    line2: const Color.fromRGBO(25, 26, 30, .18),
    ink: const Color(0xFF191A1E),
    ink2: const Color(0xFF494B54),
    ink3: const Color(0xFF646773),
    ink4: const Color(0xFF818391),
    accent: const Color(0xFFF7A400),
    onAccent: const Color(0xFF191A1E),
    accentSoft: const Color.fromRGBO(247, 164, 0, .16),
    flash: const Color.fromRGBO(255, 223, 0, .55),
    negative: const Color(0xFFB3261E),
    negativeSoft: const Color.fromRGBO(179, 38, 30, .09),
    positive: const Color(0xFF3FA45F),
    positiveSoft: const Color.fromRGBO(63, 164, 95, .14),
    levelOk: const Color(0xFF2A7F47),
    levelWarn: const Color(0xFFAD540B),
    levelBad: const Color(0xFFB3261E),
    kind1: const Color(0xFF1F9E95),
    kind2: const Color(0xFF5D6AD8),
    kind3: const Color(0xFFC2549B),
    kind4: const Color(0xFF8A9A2B),
    me: const Color(0xFFE8E8EB),
    code: const Color(0xFF1F64C8),
    scrim: const Color.fromRGBO(25, 26, 30, .32),
    shadow1: [_cssShadow(0, 1, 2, const Color.fromRGBO(25, 26, 30, .08))],
    shadow2: [
      _cssShadow(0, 12, 32, const Color.fromRGBO(25, 26, 30, .12)),
      _cssShadow(0, 2, 6, const Color.fromRGBO(25, 26, 30, .08)),
    ],
    knob: _knob,
    screenBg: _screenBg,
    screenInk: _screenInk,
    screenDim: _screenDim,
    screenHi: _screenHi,
    screenSel: _screenSel,
  );

  static final dark = Palette(
    page: const Color(0xFF0C0D0F),
    surface: const Color(0xFF191A1E),
    hover: const Color(0xFF191A1E),
    hoverRaised: const Color(0xFF222328),
    well: const Color(0xFF141517),
    line: const Color.fromRGBO(244, 244, 246, .08),
    line2: const Color.fromRGBO(244, 244, 246, .16),
    ink: const Color(0xFFF4F4F6),
    ink2: const Color(0xFFADAEB7),
    ink3: const Color(0xFF888B98),
    ink4: const Color(0xFF6A6D7B),
    accent: const Color(0xFFF7A400),
    onAccent: const Color(0xFF191A1E),
    accentSoft: const Color.fromRGBO(247, 164, 0, .13),
    flash: const Color.fromRGBO(255, 223, 0, .3),
    negative: const Color(0xFFFF8A7A),
    negativeSoft: const Color.fromRGBO(255, 138, 122, .12),
    positive: const Color(0xFF5CC27E),
    positiveSoft: const Color.fromRGBO(92, 194, 126, .14),
    levelOk: const Color(0xFF5CC27E),
    levelWarn: const Color(0xFFF59A52),
    levelBad: const Color(0xFFFF8A7A),
    kind1: const Color(0xFF3CC4B9),
    kind2: const Color(0xFF8590EC),
    kind3: const Color(0xFFDE7BBA),
    kind4: const Color(0xFFB3C24A),
    me: const Color(0xFF222328),
    code: const Color(0xFF82B4F2),
    scrim: const Color.fromRGBO(0, 0, 0, .6),
    shadow1: [_cssShadow(0, 1, 2, const Color.fromRGBO(0, 0, 0, .4))],
    shadow2: [
      _cssShadow(0, 12, 32, const Color.fromRGBO(0, 0, 0, .5)),
      _cssShadow(0, 2, 6, const Color.fromRGBO(0, 0, 0, .35)),
    ],
    knob: _knob,
    screenBg: _screenBg,
    screenInk: _screenInk,
    screenDim: _screenDim,
    screenHi: _screenHi,
    screenSel: _screenSel,
  );

  // The same in both themes: the switch's knob and the terminal's screen.
  static const _knob = Color(0xFFFFFFFF);
  static const _screenBg = Color(0xFF0F1013);
  static const _screenInk = Color(0xFFD9DAE0);
  static const _screenDim = Color(0xFF7E808D);
  static const _screenHi = Color(0xFFF7A400);
  static const _screenSel = Color(0xFFFFD25C);

  /// The reading ground: chats and lists.
  final Color page;

  /// Panels and sheets: the rail, bars, bubbles and cards.
  final Color surface;

  /// Hover and the current item on the page.
  final Color hover;

  /// Hover and the chosen item on a surface.
  final Color hoverRaised;

  /// Fields.
  final Color well;

  /// Hairlines.
  final Color line;

  /// Outlines of inactive controls.
  final Color line2;

  final Color ink;

  /// Secondary text.
  final Color ink2;

  /// Metadata.
  final Color ink3;

  /// Chevrons, separators and inactive marks; never text.
  final Color ink4;

  /// Action fills and marks; never text.
  final Color accent;
  final Color onAccent;

  /// Selection, and the hover of an action.
  final Color accentSoft;

  /// What just opened, for a moment.
  final Color flash;

  /// Failures.
  final Color negative;
  final Color negativeSoft;

  /// Done.
  final Color positive;
  final Color positiveSoft;

  /// A machine figure's level, as text and bar: green, orange and red.
  final Color levelOk;
  final Color levelWarn;
  final Color levelBad;

  /// The dots of kinds.
  final Color kind1;
  final Color kind2;
  final Color kind3;
  final Color kind4;

  /// Your bubbles.
  final Color me;

  /// Code in a sentence, with no ground of its own (the chat page's
  /// `--code`).
  final Color code;

  /// What lies under a sheet.
  final Color scrim;

  /// The lift of a chosen tab.
  final List<BoxShadow> shadow1;

  /// What floats.
  final List<BoxShadow> shadow2;

  /// A switch's knob.
  final Color knob;

  /// The terminal's screen text: its ground, its text, dimmed text, the
  /// highlight and the selection.
  final Color screenBg;
  final Color screenInk;
  final Color screenDim;
  final Color screenHi;
  final Color screenSel;

  /// The palette of [context]'s theme.
  static Palette of(BuildContext context) =>
      Theme.of(context).extension<Palette>()!;

  @override
  Palette copyWith({
    Color? page,
    Color? surface,
    Color? hover,
    Color? hoverRaised,
    Color? well,
    Color? line,
    Color? line2,
    Color? ink,
    Color? ink2,
    Color? ink3,
    Color? ink4,
    Color? accent,
    Color? onAccent,
    Color? accentSoft,
    Color? flash,
    Color? negative,
    Color? negativeSoft,
    Color? positive,
    Color? positiveSoft,
    Color? levelOk,
    Color? levelWarn,
    Color? levelBad,
    Color? kind1,
    Color? kind2,
    Color? kind3,
    Color? kind4,
    Color? me,
    Color? code,
    Color? scrim,
    List<BoxShadow>? shadow1,
    List<BoxShadow>? shadow2,
    Color? knob,
    Color? screenBg,
    Color? screenInk,
    Color? screenDim,
    Color? screenHi,
    Color? screenSel,
  }) {
    return Palette(
      page: page ?? this.page,
      surface: surface ?? this.surface,
      hover: hover ?? this.hover,
      hoverRaised: hoverRaised ?? this.hoverRaised,
      well: well ?? this.well,
      line: line ?? this.line,
      line2: line2 ?? this.line2,
      ink: ink ?? this.ink,
      ink2: ink2 ?? this.ink2,
      ink3: ink3 ?? this.ink3,
      ink4: ink4 ?? this.ink4,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentSoft: accentSoft ?? this.accentSoft,
      flash: flash ?? this.flash,
      negative: negative ?? this.negative,
      negativeSoft: negativeSoft ?? this.negativeSoft,
      positive: positive ?? this.positive,
      positiveSoft: positiveSoft ?? this.positiveSoft,
      levelOk: levelOk ?? this.levelOk,
      levelWarn: levelWarn ?? this.levelWarn,
      levelBad: levelBad ?? this.levelBad,
      kind1: kind1 ?? this.kind1,
      kind2: kind2 ?? this.kind2,
      kind3: kind3 ?? this.kind3,
      kind4: kind4 ?? this.kind4,
      me: me ?? this.me,
      code: code ?? this.code,
      scrim: scrim ?? this.scrim,
      shadow1: shadow1 ?? this.shadow1,
      shadow2: shadow2 ?? this.shadow2,
      knob: knob ?? this.knob,
      screenBg: screenBg ?? this.screenBg,
      screenInk: screenInk ?? this.screenInk,
      screenDim: screenDim ?? this.screenDim,
      screenHi: screenHi ?? this.screenHi,
      screenSel: screenSel ?? this.screenSel,
    );
  }

  /// Mixes two palettes as the theme turns, so every colour cross-fades.
  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      page: mix(page, other.page),
      surface: mix(surface, other.surface),
      hover: mix(hover, other.hover),
      hoverRaised: mix(hoverRaised, other.hoverRaised),
      well: mix(well, other.well),
      line: mix(line, other.line),
      line2: mix(line2, other.line2),
      ink: mix(ink, other.ink),
      ink2: mix(ink2, other.ink2),
      ink3: mix(ink3, other.ink3),
      ink4: mix(ink4, other.ink4),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      accentSoft: mix(accentSoft, other.accentSoft),
      flash: mix(flash, other.flash),
      negative: mix(negative, other.negative),
      negativeSoft: mix(negativeSoft, other.negativeSoft),
      positive: mix(positive, other.positive),
      positiveSoft: mix(positiveSoft, other.positiveSoft),
      levelOk: mix(levelOk, other.levelOk),
      levelWarn: mix(levelWarn, other.levelWarn),
      levelBad: mix(levelBad, other.levelBad),
      kind1: mix(kind1, other.kind1),
      kind2: mix(kind2, other.kind2),
      kind3: mix(kind3, other.kind3),
      kind4: mix(kind4, other.kind4),
      me: mix(me, other.me),
      code: mix(code, other.code),
      scrim: mix(scrim, other.scrim),
      shadow1: BoxShadow.lerpList(shadow1, other.shadow1, t)!,
      shadow2: BoxShadow.lerpList(shadow2, other.shadow2, t)!,
      knob: mix(knob, other.knob),
      screenBg: mix(screenBg, other.screenBg),
      screenInk: mix(screenInk, other.screenInk),
      screenDim: mix(screenDim, other.screenDim),
      screenHi: mix(screenHi, other.screenHi),
      screenSel: mix(screenSel, other.screenSel),
    );
  }
}

/// A CSS `box-shadow: <x> <y> <blur> <color>` as Flutter paints it.
///
/// CSS blurs with a sigma of half its blur radius, and [BoxShadow] turns its
/// blur radius `r` into the sigma `0.57735 r + 0.5`.
BoxShadow _cssShadow(double x, double y, double blur, Color color) {
  return BoxShadow(
    offset: Offset(x, y),
    blurRadius: (blur / 2 - 0.5) / 0.57735,
    color: color,
  );
}
