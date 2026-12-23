import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/code_wrap.dart' show CodeWrapButton;
import 'package:ruddr_flutter/src/shell/files_view.dart' show WorktreePicker;
import 'package:ruddr_flutter/src/shell/project_work.dart' show CodeSwitch;
import 'package:ruddr_flutter/src/shell/vs_code.dart' show VsCodeButton;
import 'package:ruddr_flutter/src/widgets/giving_head.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/switch_band.dart';

import '../support/app.dart';
import '../support/files_fixtures.dart';
import '../support/work_fixtures.dart';
import 'project_code_test.dart' show openCode;

// Code's head gives way in a narrow window (L482; look.md, *Tabs*): what
// comes after its name first, then its switch's tabs' sides, then, while
// Files shows, the worktree's words, then the name, which ends in …; where
// even that can't hold them, the switch stands on a row of its own under
// the head. Nothing in it ever overlaps or stands past its end. kestrel's
// head reads Code, then "kestrel · ~/code/kestrel", its switch, and with
// Files its worktree "kestrel · projects", and Wrap and VS Code while a
// file is open. The windows are the app's, at its zoom, the rail as wide
// as drawn.

/// Code's head.
Finder get codeHead => find.byType(GivingHead);

/// What [finder] finds in Code's head.
Finder inCodeHead(Finder finder) =>
    find.descendant(of: codeHead, matching: finder);

/// The worktree's chip in Code's head.
Finder get worktreeChip => inCodeHead(find.byType(WorktreePicker));

/// Whether the one line [text] finds ends in … where its whole words
/// don't fit.
bool endsCut(WidgetTester tester, Finder text) =>
    tester.renderObject<RenderParagraph>(text).didExceedMaxLines;

/// Whether the one line [text] finds shows its first character, as a line
/// that ends in … does where it has the room for it.
bool showsFirst(WidgetTester tester, Finder text) => tester
    .renderObject<RenderParagraph>(text)
    .getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 1))
    .any((box) => box.right > box.left);

/// What in Code's head gave way: what comes after its name, its tabs'
/// sides, narrower than whole beside its name, the worktree's words while
/// Files shows, and its name; and whether its switch stands under it, in a
/// band of its own.
({bool detail, bool tabs, bool worktree, bool name, bool switchUnder}) gaveWay(
  WidgetTester tester,
) {
  final tabs = inCodeHead(find.byType(CodeSwitch));
  final worktree = find.descendant(
    of: worktreeChip,
    matching: find.text('kestrel · projects'),
  );
  return (
    detail: endsCut(tester, inCodeHead(find.text('kestrel · ~/code/kestrel'))),
    tabs:
        tabs.evaluate().isNotEmpty &&
        tester.getSize(tabs).width <
            CodeSwitch.widthsIn(tester.element(tabs)).whole -
                precisionErrorTolerance,
    worktree: worktree.evaluate().isNotEmpty && endsCut(tester, worktree),
    name: endsCut(tester, inCodeHead(find.text('Code'))),
    switchUnder: find
        .descendant(
          of: find.byType(SwitchBand),
          matching: find.byType(CodeSwitch),
        )
        .evaluate()
        .isNotEmpty,
  );
}

/// Where the parts of Code's head that stand in it overlap the next, or
/// stand past the head, each as "Code over the switch" or "Wrap past the
/// head": none where each stands inside it, apart from the next, in their
/// order: Code, its switch, the worktree, Wrap and VS Code.
List<String> overlapsIn(WidgetTester tester) {
  final head = tester.getRect(codeHead).inflate(precisionErrorTolerance);
  final parts = [
    ('Code', inCodeHead(find.text('Code'))),
    ('the switch', inCodeHead(find.byType(CodeSwitch))),
    ('the worktree', worktreeChip),
    ('Wrap', inCodeHead(find.byType(CodeWrapButton))),
    ('VS Code', inCodeHead(find.byType(VsCodeButton))),
  ];
  final shown = [
    for (final (name, finder) in parts)
      if (finder.evaluate().isNotEmpty) (name, tester.getRect(finder)),
  ];
  return [
    for (final (name, rect) in shown)
      if (rect.left < head.left || rect.right > head.right)
        '$name past the head',
    for (var at = 1; at < shown.length; at++)
      if (shown[at - 1].$2.right > shown[at].$2.left + precisionErrorTolerance)
        '${shown[at - 1].$1} over ${shown[at].$1}',
  ];
}

/// Starts the app on kestrel, in a desktop's window [window] wide and 800
/// tall at the app's zoom, the rail as drawn, and lets it settle.
Future<void> startOnKestrelIn(WidgetTester tester, double window) async {
  await startOnKestrel(
    tester,
    CodeFiles.backend(
      chats: CodeWork.chats,
      worktrees: CodeFiles.worktrees,
      files: CodeFiles.files,
    ),
    frame: FakeFrame(),
  );
  tester.view.physicalSize = Size(window, 800);
  await tester.pumpAndSettle();
}

/// Opens kestrel's Code and shows its Files, as a click on Files in its
/// switch does, and lets it settle.
Future<void> openCodeFiles(WidgetTester tester) async {
  await openCode(tester);
  await showFiles(tester);
}

void main() {
  testWidgets("Given kestrel in a window 1280 wide, "
      'when its Code shows its Files, '
      'then nothing in its head gives way.', (tester) async {
    await startOnKestrelIn(tester, 1280);

    await openCodeFiles(tester);

    expect(gaveWay(tester), (
      detail: false,
      tabs: false,
      worktree: false,
      name: false,
      switchUnder: false,
    ));
  });

  testWidgets("Given kestrel in a window 900 wide, "
      'when its Code shows its Files, '
      'then what comes after its name alone gives way.', (tester) async {
    await startOnKestrelIn(tester, 900);

    await openCodeFiles(tester);

    expect(gaveWay(tester), (
      detail: true,
      tabs: false,
      worktree: false,
      name: false,
      switchUnder: false,
    ));
  });

  testWidgets("Given kestrel in a window 800 wide, "
      'when its Code shows its Files, '
      "then its tabs' sides narrow too, the worktree and the name whole.", (
    tester,
  ) async {
    await startOnKestrelIn(tester, 800);

    await openCodeFiles(tester);

    expect(gaveWay(tester), (
      detail: true,
      tabs: true,
      worktree: false,
      name: false,
      switchUnder: false,
    ));
  });

  testWidgets("Given kestrel in a window 740 wide, "
      'when its Code shows its Files, '
      "then the worktree's words end in … too, the name whole.", (
    tester,
  ) async {
    await startOnKestrelIn(tester, 740);

    await openCodeFiles(tester);

    expect(gaveWay(tester), (
      detail: true,
      tabs: true,
      worktree: true,
      name: false,
      switchUnder: false,
    ));
  });

  testWidgets("Given kestrel in a window 670 wide, "
      'when its Code shows its Files, '
      'then its name ends in … too, its switch still beside it.', (
    tester,
  ) async {
    await startOnKestrelIn(tester, 670);

    await openCodeFiles(tester);

    expect(gaveWay(tester), (
      detail: true,
      tabs: true,
      worktree: true,
      name: true,
      switchUnder: false,
    ));
  });

  testWidgets(
    "Given kestrel in a window 640 wide, "
    'when its Code shows its Files, '
    'then its switch stands on a row of its own under the head, its name whole again.',
    (tester) async {
      await startOnKestrelIn(tester, 640);

      await openCodeFiles(tester);

      expect(gaveWay(tester), (
        detail: true,
        tabs: false,
        worktree: true,
        name: false,
        switchUnder: true,
      ));
    },
  );

  testWidgets(
    "Given kestrel in a window 600 wide, the narrowest a desktop's is, "
    'when its Code shows its Files, '
    'then each part of its head stands inside it, apart from the next, the worktree with its chevron.',
    (tester) async {
      await startOnKestrelIn(tester, 600);

      await openCodeFiles(tester);

      final chevron = find.descendant(
        of: worktreeChip,
        matching: findGlyph(Glyphs.chevronDown),
      );
      expect(overlapsIn(tester), isEmpty);
      expect(
        tester
            .getRect(codeHead)
            .inflate(precisionErrorTolerance)
            .contains(tester.getRect(chevron).bottomRight),
        isTrue,
      );
    },
  );

  testWidgets(
    "Given kestrel in a window 600 wide, the narrowest a desktop's is, "
    'when its Code shows its Files, '
    "then the worktree's words end in … after their first letter.",
    (tester) async {
      await startOnKestrelIn(tester, 600);

      await openCodeFiles(tester);

      final words = find.descendant(
        of: worktreeChip,
        matching: find.text('kestrel · projects'),
      );
      expect(
        (cut: endsCut(tester, words), first: showsFirst(tester, words)),
        (cut: true, first: true),
      );
    },
  );

  testWidgets(
    "Given kestrel in a window 600 wide, the narrowest a desktop's is, its Code showing its Files, "
    'when a file opens, '
    'then each part of its head stands inside it, apart from the next, Wrap and VS Code with them.',
    (tester) async {
      await startOnKestrelIn(tester, 600);
      await openCodeFiles(tester);

      await openFileInFiles(tester, CodeFiles.socketPath);

      expect(overlapsIn(tester), isEmpty);
      expect(inCodeHead(find.byType(VsCodeButton)), findsOneWidget);
    },
  );

  testWidgets(
    "Given kestrel in a window 600 wide, the narrowest a desktop's is, "
    'when its Code opens on its Work, '
    'then each part of its head stands inside it, apart from the next.',
    (tester) async {
      await startOnKestrelIn(tester, 600);

      await openCode(tester);

      expect(overlapsIn(tester), isEmpty);
    },
  );
}
