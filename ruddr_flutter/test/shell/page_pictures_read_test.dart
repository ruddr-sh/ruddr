import 'dart:async' show Completer;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/diagram.dart' show DiagramWhy;
import 'package:ruddr_flutter/src/shell/page_pictures.dart' show PictureSizes;
import 'package:ruddr_flutter/src/shell/page_texts.dart'
    show FilesPageTexts, picturesBeside;
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/descendant.dart';
import '../support/diagrams.dart';
import '../support/fixtures.dart' show Projects;
import '../support/images.dart' show fakeClipboard;
import '../support/keys.dart' show pressKey;
import '../support/page_find.dart';
import '../support/pages.dart';
import '../support/read_page.dart';
import '../support/readme_page.dart';
import '../support/selection.dart' show clickAt;
import '../support/type_in_page.dart' show typeInRead;
import 'markdown_page_changes_test.dart' show markdownPage;
import 'new_page_test.dart' show livePagesOf;

// What a Markdown page draws among its words where you read it (docs.md, *You type
// into the page*; A764), and where you type in it: an SVG, badges side by side, a
// picture between two words, and a Mermaid block as its drawing.

/// Shows a README that reads [text] beside Design pages, given the window, the
/// pictures of the gauge's beside it.
Future<void> _openReadme(
  WidgetTester tester, {
  String text = readme,
  FakePageWeb? web,
}) async {
  final backend = markdownPage(v1: text);
  putBesidePage(backend);
  await startWithPage(tester, backend, web ?? FakePageWeb());
  await openPageExpanded(tester);
  await letPageSettle(tester);
}

/// The one drawing of a Mermaid block on the page.
Finder get _drawing => descendant(of: drawnPage, matching: drawnDiagrams);

/// Chooses [mode] in the page's head.
Future<void> _choose(WidgetTester tester, String mode) async {
  await tester.tap(inLiveHead(find.text(mode)));
  await letPageSettle(tester);
}

/// Where the README's logo, its badges, its dial, the words round that and its
/// drawing stand, in whole pixels.
List<(int, int)> _placesOnReadme(WidgetTester tester) => [
  for (final at in [
    for (final block in ['The gauge', badges, dialed])
      for (final picture in picturesOfRead(tester, block)) picture.topLeft,
    ..._wordsRound(tester),
    tester.getTopLeft(_drawing),
  ])
    (at.dx.round(), at.dy.round()),
];

/// Clicks the middle of [at] with Ctrl held.
Future<void> _noteAt(WidgetTester tester, Rect at) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await clickAt(tester, at.center, times: 1);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await letPageSettle(tester);
}

/// Shows a page of the paragraph with the dial, sixty berths under it, the dial's
/// file coming once [comes] does; its pictures' [sizes] kept with those of others.
Future<void> _readWithDial(
  WidgetTester tester, {
  required Future<void> Function() comes,
  PictureSizes? sizes,
}) => readPage(
  tester,
  '$_dialed\n\n${berthsTo(60)}',
  pictures: picturesBeside(
    'README.md',
    at: '1',
    sizes: sizes,
    read: (_) async {
      await comes();
      return dial;
    },
  ),
);

/// The paragraph with the dial, as the file has it.
const _dialed =
    'The gauge ![dial](dial.png) reads the tide at the slipway every six '
    'minutes, and tells the harbor master before a berth is dry.';

/// A server whose files of Files' come once [until] does, at once with none.
class _FilesLater extends FakeBackend {
  Future<void>? until;

  @override
  Future<Uint8List> filesPageFile(
    ProjectId project,
    String worktree,
    String path,
  ) async {
    if (until case final until?) await until;
    return super.filesPageFile(project, worktree, path);
  }
}

/// Reads the README.md of [project]'s [worktree] as Files opens it on [server]: its
/// logo.svg, and words under it.
Future<void> _readInFiles(
  WidgetTester tester,
  FakeBackend server,
  Project project,
  String worktree,
) async {
  const file = 'README.md';
  const text = '![The logo](logo.svg)\n\n$_underLogo\n';
  await tester.pumpWidget(const SizedBox.shrink());
  await readPage(
    tester,
    text,
    pictures: FilesPageTexts(server, (
      project: project.id,
      worktree: worktree,
      path: file,
    ), (_) => text).picturesOf((version: 1, file: file)),
  );
}

const _underLogo = 'Its log is kept for a year.';

/// Where the words before the dial stand, those after it, and its line's last.
List<Offset> _wordsRound(WidgetTester tester) => [
  for (final word in ['gauge', 'reads', 'slipway', 'dry'])
    middleOfRead(tester, dialed, word),
];

void main() {
  group('Given the README of a gauge, its logo, badges and dial beside it,', () {
    testWidgets('when it is opened, '
        'then its logo, an SVG, is drawn as large as its file says.', (
      tester,
    ) async {
      await _openReadme(tester);

      final logo = picturesOfRead(tester, 'The gauge').single;
      expect(logo.width / logo.height, moreOrLessEquals(240 / 64, epsilon: .1));
    });

    testWidgets('when it is opened, '
        'then its three badges stand on one line, each after the last.', (
      tester,
    ) async {
      await _openReadme(tester);

      final [build, coverage, licence] = picturesOfRead(tester, badges);
      expect({
        for (final badge in [build, coverage, licence]) badge.bottom.round(),
      }, hasLength(1));
      expect(build.right, lessThan(coverage.left));
      expect(coverage.right, lessThan(licence.left));
    });

    testWidgets('when it is opened, '
        'then its dial stands between the words round it.', (tester) async {
      await _openReadme(tester);

      final dial = picturesOfRead(tester, dialed).single;
      final before = middleOfRead(tester, dialed, 'gauge');
      final after = middleOfRead(tester, dialed, 'reads');
      expect(before.dx, lessThan(dial.left));
      expect(after.dx, greaterThan(dial.right));
      expect(after.dy, moreOrLessEquals(before.dy, epsilon: .5));
    });

    testWidgets(
      'when it is opened, '
      'then its Mermaid block is a drawing, and none of its lines is written.',
      (tester) async {
        await _openReadme(tester);

        expect(_drawing, findsOneWidget);
        expect(
          descendant(
            of: drawnPage,
            matching: find.textContaining('flowchart LR', findRichText: true),
          ),
          findsNothing,
        );
      },
    );

    testWidgets('when its first badge is clicked, which is a link, '
        'then the page it leads to opens.', (tester) async {
      await _openReadme(tester, web: siteWeb());

      await clickAt(
        tester,
        picturesOfRead(tester, badges).first.center,
        times: 1,
      );
      await letPageSettle(tester);

      expect(livePagesOf(tester), [Uri.parse('https://ci.example/gauge')]);
    });

    testWidgets('when words from before its dial to after it are selected, '
        "then what's copied has the dial's name between them.", (tester) async {
      final clipboard = fakeClipboard(tester);
      await _openReadme(tester);

      await dragRead(tester, block: dialed, from: 'gauge', to: 'reads');
      await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);

      expect(clipboard.text, 'gauge dial reads');
    });

    testWidgets('when Edit is chosen, '
        'then its words, its pictures and its drawing stand where they did.', (
      tester,
    ) async {
      await _openReadme(tester);
      final stood = _placesOnReadme(tester);

      await _choose(tester, 'Edit');

      expect(_placesOnReadme(tester), stood);
    });

    testWidgets('when its Find looks for the chart, which its drawing says, '
        'then the drawing is in sight.', (tester) async {
      await _openReadme(tester);
      await clickRead(tester, 'Its log is kept for a year.', 'log');
      await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
      await letPageSettle(tester);

      await findOnPage(tester, 'chart[Chart]');

      expect(
        tester.getRect(drawnPage).contains(tester.getCenter(_drawing)),
        isTrue,
      );
    });
  });

  group(
    "Given a page of two paragraphs, the gauge's three badges in a row between them,",
    () {
      const over = 'Tide and berths.';
      const under = 'The gauge reads.';
      const text =
          '$over\n\n'
          '![build passing](build.svg) ![coverage 98%](coverage.svg) ![licence MIT](licence.svg)\n\n'
          '$under\n';

      testWidgets(
        'when words from the first paragraph to the second are selected, '
        "then what's copied has the name of each badge between them.",
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await _openReadme(tester, text: text);

          await dragRead(
            tester,
            block: over,
            from: 'and',
            toBlock: under,
            to: 'gauge',
          );
          await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);

          expect(clipboard.text, 'and berths.\n$badges\nThe gauge');
        },
      );

      testWidgets(
        'when words from the second paragraph up to the first are selected, '
        "then what's copied has the name of each badge between them.",
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await _openReadme(tester, text: text);

          await dragRead(
            tester,
            block: under,
            from: ' reads',
            toBlock: over,
            to: 'Tide ',
          );
          await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);

          expect(clipboard.text, 'and berths.\n$badges\nThe gauge');
        },
      );
    },
  );

  testWidgets(
    'Given a page of two paragraphs, two badges between them with nothing between the two, '
    'when words from the first paragraph to the second are selected, '
    "then what's copied has the names of both badges.",
    (tester) async {
      final clipboard = fakeClipboard(tester);
      await _openReadme(
        tester,
        text:
            'Tide and berths.\n\n'
            '![coverage 98%](coverage.svg)![licence MIT](licence.svg)\n\n'
            'The gauge reads.\n',
      );

      await dragRead(
        tester,
        block: 'Tide and berths.',
        from: 'and',
        toBlock: 'The gauge reads.',
        to: 'gauge',
      );
      await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);

      expect(clipboard.text, 'and berths.\ncoverage 98%licence MIT\nThe gauge');
    },
  );

  group(
    'Given a page of two paragraphs, the second begun by a badge named X, its words right after it,',
    () {
      const over = 'Tide and berths.';
      const under = 'XBuild passed.';
      const text = '$over\n\n![X](build.svg)Build passed.\n';

      testWidgets('when the first of those words is selected, '
          "then what's copied is that word alone.", (tester) async {
        final clipboard = fakeClipboard(tester);
        await _openReadme(tester, text: text);

        await dragRead(tester, block: under, from: 'Build', to: 'Build');
        await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);

        expect(clipboard.text, 'Build');
      });

      testWidgets(
        'when words from the first paragraph to that one are selected, '
        "then what's copied has the badge's name before it.",
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await _openReadme(tester, text: text);

          await dragRead(
            tester,
            block: over,
            from: 'and',
            toBlock: under,
            to: 'Build',
          );
          await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);

          expect(clipboard.text, 'and berths.\nXBuild');
        },
      );
    },
  );

  testWidgets(
    'Given a paragraph begun by a badge named build passing, its words right after it, '
    'when the first of those words is selected, '
    "then what's copied is that word alone.",
    (tester) async {
      final clipboard = fakeClipboard(tester);
      await _openReadme(
        tester,
        text: '![build passing](build.svg)Tide and berths.\n',
      );

      await dragRead(
        tester,
        block: 'build passingTide and berths.',
        from: 'Tide',
        to: 'Tide',
      );
      await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);

      expect(clipboard.text, 'Tide');
    },
  );

  group(
    'Given a page with a dial between two of its words, sixty berths under them, its file slow to come,',
    () {
      testWidgets('when the dial comes, '
          'then it is as large as its file says.', (tester) async {
        final comes = Completer<void>();
        await _readWithDial(tester, comes: () => comes.future);

        comes.complete();
        await letPageSettle(tester);

        expect(picturesOfRead(tester, dialed).single.size, const Size(48, 48));
      });

      testWidgets(
        'when the page is read on past the dial, and the dial comes, '
        'then the berth you read stays where it stood, the page longer over it.',
        (tester) async {
          final comes = Completer<void>();
          await _readWithDial(tester, comes: () => comes.future);
          await readDownTo(tester, 150);
          final stood = tester.getTopLeft(readBlock(berth(8)));
          final depth = depthOfRead(tester);

          comes.complete();
          await letPageSettle(tester);

          expect(
            (
              stands: tester.getTopLeft(readBlock(berth(8))),
              longer: depthOfRead(tester) > depth,
            ),
            (stands: stood, longer: true),
          );
        },
      );

      testWidgets('when the dial comes, and the page is opened again, '
          'then its words stand where they did, before the dial comes again.', (
        tester,
      ) async {
        final sizes = PictureSizes();
        await _readWithDial(tester, comes: () async {}, sizes: sizes);
        final stood = _wordsRound(tester);
        await tester.pumpWidget(const SizedBox.shrink());

        await _readWithDial(
          tester,
          comes: () => Completer<void>().future,
          sizes: sizes,
        );

        expect(_wordsRound(tester), stood);
      });
    },
  );

  testWidgets(
    'Given the README.md of two projects, each with a logo.svg of its own beside it, one 64 tall and the other 20, both read once in Files, '
    'when the first is read again, its logo slow to come, '
    'then its words stand where they did, under the room of its own logo.',
    (tester) async {
      const gauge = 'gauge';
      const pier = 'pier';
      final server = _FilesLater()
        ..filesPageFiles[(gauge, 'logo.svg')] = logo
        ..filesPageFiles[(pier, 'logo.svg')] = badge('pier', 'open', width: 96);
      await _readInFiles(tester, server, Projects.kestrel, gauge);
      final stood = tester.getTopLeft(readBlock(_underLogo));
      await _readInFiles(tester, server, Projects.basalt, pier);
      server.until = Completer<void>().future;

      await _readInFiles(tester, server, Projects.kestrel, gauge);

      expect(tester.getTopLeft(readBlock(_underLogo)), stood);
    },
  );

  group('Given a page whose last line defines the link in its first,', () {
    const text = 'See the [chart].\n\nIt has the year.\n\n[chart]: harbor.md\n';
    final definition = descendant(
      of: drawnPage,
      matching: find.textContaining('[chart]: harbor.md', findRichText: true),
    );

    testWidgets('when it is opened, '
        'then the definition is nowhere on it.', (tester) async {
      await _openReadme(tester, text: text);

      expect(definition, findsNothing);
    });

    testWidgets('when Edit is chosen, '
        'then the definition stands as its line.', (tester) async {
      await _openReadme(tester, text: text);

      await _choose(tester, 'Edit');

      expect(definition, findsOneWidget);
    });

    testWidgets('when words are typed in Edit and Read is chosen, '
        'then the page reads them, and the definition is nowhere on it.', (
      tester,
    ) async {
      await _openReadme(tester, text: text);
      await _choose(tester, 'Edit');
      await typeInRead(tester, 'It has the year.', ' And more.');

      await _choose(tester, 'Read');

      expect(readBlock('It has the year. And more.'), findsOneWidget);
      expect(definition, findsNothing);
    });
  });

  testWidgets('Given a README whose first picture is not beside it, '
      'when it is opened, '
      "then the picture's name stands in its line.", (tester) async {
    await _openReadme(tester, text: 'The ![pier](pier.png) is open.\n');

    expect(picturesOfRead(tester, 'The pier is open.'), isEmpty);
    expect(
      descendant(
        of: drawnPage,
        matching: find.textContaining('pier', findRichText: true),
      ),
      findsOneWidget,
    );
  });

  group(
    'Given a README with a picture alone under its words, not beside it,',
    () {
      const text = 'The slipway is open.\n\n![pier](pier.png)\n';
      final name = descendant(
        of: drawnPage,
        matching: find.textContaining('pier', findRichText: true),
      );

      testWidgets('when it is opened, '
          "then the picture's name stands in its place.", (tester) async {
        await _openReadme(tester, text: text);

        expect(name, findsOneWidget);
      });

      testWidgets('when Edit is chosen, '
          "then the picture's name stands in its place.", (tester) async {
        await _openReadme(tester, text: text);

        await _choose(tester, 'Edit');

        expect(name, findsOneWidget);
      });
    },
  );

  testWidgets('Given a README whose Mermaid block has an arrow to nowhere, '
      'when it is opened, '
      'then its lines stand as they are written, and why under them.', (
    tester,
  ) async {
    await _openReadme(tester, text: '${Diagrams.block(Diagrams.broken)}\n');

    expect(_drawing, findsNothing);
    final line = tester.getRect(textOfRead('  chat -->'));
    final why = tester.getRect(
      descendant(of: drawnPage, matching: find.byType(DiagramWhy)),
    );
    expect(why.top, greaterThanOrEqualTo(line.bottom));
  });

  testWidgets('Given a page with a Mermaid drawing, '
      'when the drawing is clicked with Ctrl held, '
      'then the note asked for is on its whole block, round the drawing.', (
    tester,
  ) async {
    final (surface: _, :told) = await readPage(tester, readme);
    final drawn = tester.getRect(_drawing);

    await _noteAt(tester, drawn);

    final note = told.whereType<PageNoteClick>().single;
    expect(note.tag, 'pre');
    expect(note.rect.expandToInclude(drawn), note.rect);
  });
}
