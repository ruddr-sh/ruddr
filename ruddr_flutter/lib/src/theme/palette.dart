import 'package:flutter/material.dart';

import '../model/seti_map.dart' show SetiInk, setiDark, setiLight;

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
    required this.onNegative,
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
    required this.github,
    required this.merged,
    required this.me,
    required this.code,
    required this.codeInks,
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
    onNegative: const Color(0xFFFFFFFF),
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
    github: const Color(0xFF0969DA),
    merged: const Color(0xFF8250DF),
    me: const Color(0xFFE8E8EB),
    code: const Color(0xFF1F64C8),
    codeInks: CodeInks.light,
    scrim: const Color.fromRGBO(25, 26, 30, .32),
    shadow1: [cssBoxShadow(0, 1, 2, const Color.fromRGBO(25, 26, 30, .08))],
    shadow2: [
      cssBoxShadow(0, 12, 32, const Color.fromRGBO(25, 26, 30, .12)),
      cssBoxShadow(0, 2, 6, const Color.fromRGBO(25, 26, 30, .08)),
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
    onNegative: const Color(0xFF191A1E),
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
    github: const Color(0xFF5C9DF8),
    merged: const Color(0xFFAB7DF8),
    me: const Color(0xFF222328),
    code: const Color(0xFF82B4F2),
    codeInks: CodeInks.dark,
    scrim: const Color.fromRGBO(0, 0, 0, .6),
    shadow1: [cssBoxShadow(0, 1, 2, const Color.fromRGBO(0, 0, 0, .4))],
    shadow2: [
      cssBoxShadow(0, 12, 32, const Color.fromRGBO(0, 0, 0, .5)),
      cssBoxShadow(0, 2, 6, const Color.fromRGBO(0, 0, 0, .35)),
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

  /// What stands on the negative, such as Delete's words: white on the light
  /// theme's red, where the accent's dark ink reads 2.7:1, and that ink on
  /// the dark theme's (design page 59, L329).
  final Color onNegative;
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

  /// GitHub's blue, which a comment for GitHub wears in a review, as a
  /// note wears [kind3] (review.md, *Round 6*'s *A note's card*; page 93's
  /// `--gh`).
  final Color github;

  /// GitHub's purple, which a merged pull request's state wears (page 156's
  /// `.stc.merged`).
  final Color merged;

  /// Your bubbles.
  final Color me;

  /// Code in a sentence, with no ground of its own (the chat page's
  /// `--code`).
  final Color code;

  /// Code's own inks, as VS Code draws code (A129).
  final CodeInks codeInks;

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
    Color? onNegative,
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
    Color? github,
    Color? merged,
    Color? me,
    Color? code,
    CodeInks? codeInks,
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
      onNegative: onNegative ?? this.onNegative,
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
      github: github ?? this.github,
      merged: merged ?? this.merged,
      me: me ?? this.me,
      code: code ?? this.code,
      codeInks: codeInks ?? this.codeInks,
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
      onNegative: mix(onNegative, other.onNegative),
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
      github: mix(github, other.github),
      merged: mix(merged, other.merged),
      me: mix(me, other.me),
      code: mix(code, other.code),
      codeInks: codeInks.lerp(other.codeInks, t),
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

/// What the rows under it stand on, as a sheet over the window tells its
/// own: a surface, or the page, which rows stand on where nothing says
/// (L512). A row's hover goes by it ([hoverOf]), as one row stands in the @
/// list over the page and in Send to an agent's sheet on the surface.
class StandingOn extends InheritedWidget {
  const StandingOn({super.key, required this.raised, required super.child});

  /// Whether they stand on a surface, rather than on the page.
  final bool raised;

  /// The hover of a row at [context], by what it stands on: the raised one
  /// on a surface, the page's on the page ([Palette.hover]), whose colour
  /// a surface has in both themes.
  static Color hoverOf(BuildContext context) {
    final palette = Palette.of(context);
    final raised =
        context.dependOnInheritedWidgetOfExactType<StandingOn>()?.raised ??
        false;
    return raised ? palette.hoverRaised : palette.hover;
  }

  /// The ground of what floats over what stands at [context], as the menu
  /// over the words you hold: a surface over the page, as a menu's own, and
  /// the raised one over a surface, so that it's never what it floats on
  /// (L744).
  static Color floatOver(BuildContext context) {
    final palette = Palette.of(context);
    final raised =
        context.getInheritedWidgetOfExactType<StandingOn>()?.raised ?? false;
    return raised ? palette.hoverRaised : palette.surface;
  }

  @override
  bool updateShouldNotify(StandingOn oldWidget) => oldWidget.raised != raised;
}

/// A CSS `box-shadow: <x> <y> <blur> <color>` as Flutter paints it.
///
/// CSS blurs with a sigma of half its blur radius, and [BoxShadow] turns its
/// blur radius `r` into the sigma `0.57735 r + 0.5`.
BoxShadow cssBoxShadow(double x, double y, double blur, Color color) {
  return BoxShadow(
    offset: Offset(x, y),
    blurRadius: (blur / 2 - 0.5) / 0.57735,
    color: color,
  );
}

/// Code's inks, as VS Code's Dark+ and Light+ themes draw code (A129; as
/// the review's first design does): its plain text, then each kind's colour
/// (theme/highlight.dart), and a link's, as Ctrl+hover shows a name.
@immutable
class CodeInks {
  const CodeInks({
    required this.ink,
    required this.keyword,
    required this.control,
    required this.type,
    required this.function,
    required this.variable,
    required this.constant,
    required this.string,
    required this.number,
    required this.comment,
    required this.regexp,
    required this.escape,
    required this.tag,
    required this.key,
    required this.value,
    required this.link,
    required this.brackets,
    required this.ground,
    required this.added,
    required this.removed,
    required this.guide,
    required this.place,
    required this.placeWritten,
    required this.placeEdge,
    required this.selection,
    required this.cursorEdge,
    required this.hovered,
    required this.typeMark,
    required this.functionMark,
    required this.seti,
    required this.blame,
  });

  /// Light+'s.
  static const light = CodeInks(
    ink: Color(0xFF000000),
    keyword: Color(0xFF0000FF),
    control: Color(0xFFAF00DB),
    type: Color(0xFF267F99),
    function: Color(0xFF795E26),
    variable: Color(0xFF001080),
    constant: Color(0xFF0070C1),
    string: Color(0xFFA31515),
    number: Color(0xFF098658),
    comment: Color(0xFF008000),
    regexp: Color(0xFF811F3F),
    escape: Color(0xFFEE0000),
    tag: Color(0xFF800000),
    key: Color(0xFF0451A5),
    value: Color(0xFF0000FF),
    link: Color(0xFF0000FF),
    brackets: [Color(0xFF0431FA), Color(0xFF319331), Color(0xFF7B3814)],
    ground: Color(0xFFFFFFFF),
    added: Color(0xFFE6F4EA),
    removed: Color(0xFFFBE9E7),
    // #D3D3D3 at a third.
    guide: Color(0x54D3D3D3),
    place: Color(0x24575757),
    placeWritten: Color(0x2B0E639C),
    placeEdge: Color(0x47575757),
    selection: Color(0xFFADD6FF),
    cursorEdge: Color(0x0B191A1E),
    hovered: Color(0xFFF4F4F6),
    typeMark: Color(0xFFD67E00),
    functionMark: Color(0xFF8F55C8),
    seti: setiLight,
    blame: Color(0x5C000000),
  );

  /// Dark+'s.
  static const dark = CodeInks(
    ink: Color(0xFFD4D4D4),
    keyword: Color(0xFF569CD6),
    control: Color(0xFFC586C0),
    type: Color(0xFF4EC9B0),
    function: Color(0xFFDCDCAA),
    variable: Color(0xFF9CDCFE),
    constant: Color(0xFF4FC1FF),
    string: Color(0xFFCE9178),
    number: Color(0xFFB5CEA8),
    comment: Color(0xFF6A9955),
    regexp: Color(0xFFD16969),
    escape: Color(0xFFD7BA7D),
    tag: Color(0xFF569CD6),
    key: Color(0xFF9CDCFE),
    value: Color(0xFFCE9178),
    link: Color(0xFF4E94CE),
    brackets: [Color(0xFFFFD700), Color(0xFFDA70D6), Color(0xFF179FFF)],
    ground: Color(0xFF121215),
    added: Color(0xFF16231B),
    removed: Color(0xFF29181A),
    // #404040 at a third.
    guide: Color(0x54404040),
    place: Color(0x1FADD6FF),
    placeWritten: Color(0x42579CD6),
    placeEdge: Color(0x42ADD6FF),
    selection: Color(0xFF264F78),
    cursorEdge: Color(0x0BF4F4F6),
    hovered: Color(0xFF18181B),
    typeMark: Color(0xFFEE9D28),
    functionMark: Color(0xFFB180D7),
    seti: setiDark,
    blame: Color(0x5CD4D4D4),
  );

  /// Plain code, which no kind colours: operators, punctuation.
  final Color ink;

  /// Keywords and modifiers, annotations too.
  final Color keyword;

  /// Keywords of control flow.
  final Color control;

  /// Types and namespaces.
  final Color type;

  /// Functions and methods.
  final Color function;

  /// Variables, parameters and properties.
  final Color variable;

  /// Constants and enums' values.
  final Color constant;
  final Color string;
  final Color number;
  final Color comment;
  final Color regexp;

  /// Escapes in a string.
  final Color escape;

  /// Tags, as YAML's keys and HTML's elements, and Markdown's headings.
  final Color tag;

  /// Keys of data, as JSON's.
  final Color key;

  /// Values of data written as words, as YAML's: a string's colour in
  /// Dark+, the keywords' in Light+.
  final Color value;

  /// A name Ctrl+hover shows as a link, as an editor's active link.
  final Color link;

  /// Brackets by their depth, as VS Code's bracket pairs colour them in
  /// each theme (A152; round 4's `--cv-b1` to `--cv-b3`): the first, the
  /// second and the third, then the first again.
  final List<Color> brackets;

  /// The code's ground, its gutter's and its kept scopes', a step above
  /// the page's black, and white in light (review.md, *Round 6*; review-r6/p1
  /// A): in a review, Files, History and the phone alike, one code view.
  final Color ground;

  /// An added line's ground and a removed one's, their gutter's too, on
  /// [ground] (review-r6/p1 A).
  final Color added;
  final Color removed;

  /// Every block's guide but the cursor's block's, one gray at every depth
  /// (L301; review.md, *Round 4*), as VS Code's indent guide
  /// (`editorIndentGuide.background1`), at a third of it (review-r6/p2 B).
  final Color guide;

  /// The places of the symbol at the cursor, boxed (round 4's `.oc` and
  /// `.ow`): where it's read, where it's written, darker, and their edge;
  /// as VS Code's word highlights.
  final Color place;
  final Color placeWritten;
  final Color placeEdge;

  /// What the cursor selects, as VS Code's selection.
  final Color selection;

  /// The two faint edges over and under the cursor's line, its only mark
  /// (round 5's `.cl2`): the ink at 4.5%, as VS Code's line highlight
  /// border.
  final Color cursorEdge;

  /// The ground of a line under the pointer, faint, at once (review.md,
  /// *Round 6*'s *Under the pointer*; page 93's `--n-hover`), where the
  /// line has no ground of its own, as an added or a removed one has.
  final Color hovered;

  /// The marks of a type's symbol and a function's in the path bar
  /// (round 4's `--cls` and `--fnc`), as VS Code's symbol icons colour them.
  final Color typeMark;
  final Color functionMark;

  /// Seti's inks, in [SetiInk]'s order, which a file's mark is drawn in
  /// (review.md, *File icons*): its light theme's or its dark one's, as VS
  /// Code's map colours them.
  final List<Color> seti;

  /// The blame at the cursor's line's end (A153), past its code, muted:
  /// code's own ink at 36% (round 5's `.bl2`), as VS Code's.
  final Color blame;

  /// The colour of a bracket [depth] deep.
  Color bracketAt(int depth) => brackets[depth % brackets.length];

  /// Seti's [ink], as this theme colours it.
  Color setiOf(SetiInk ink) => seti[ink.index];

  /// Mixes two sets of inks as the theme turns.
  CodeInks lerp(CodeInks other, double t) {
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return CodeInks(
      ink: mix(ink, other.ink),
      keyword: mix(keyword, other.keyword),
      control: mix(control, other.control),
      type: mix(type, other.type),
      function: mix(function, other.function),
      variable: mix(variable, other.variable),
      constant: mix(constant, other.constant),
      string: mix(string, other.string),
      number: mix(number, other.number),
      comment: mix(comment, other.comment),
      regexp: mix(regexp, other.regexp),
      escape: mix(escape, other.escape),
      tag: mix(tag, other.tag),
      key: mix(key, other.key),
      value: mix(value, other.value),
      link: mix(link, other.link),
      brackets: [
        for (final (at, colour) in brackets.indexed)
          mix(colour, other.brackets[at]),
      ],
      ground: mix(ground, other.ground),
      added: mix(added, other.added),
      removed: mix(removed, other.removed),
      guide: mix(guide, other.guide),
      place: mix(place, other.place),
      placeWritten: mix(placeWritten, other.placeWritten),
      placeEdge: mix(placeEdge, other.placeEdge),
      selection: mix(selection, other.selection),
      cursorEdge: mix(cursorEdge, other.cursorEdge),
      hovered: mix(hovered, other.hovered),
      typeMark: mix(typeMark, other.typeMark),
      functionMark: mix(functionMark, other.functionMark),
      seti: [
        for (final (at, colour) in seti.indexed) mix(colour, other.seti[at]),
      ],
      blame: mix(blame, other.blame),
    );
  }
}
