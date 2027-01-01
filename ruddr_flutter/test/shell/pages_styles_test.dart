import 'dart:async';
import 'dart:convert' show utf8;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListRowGround;
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glide_column.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/middle_cut.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/pictured_fixtures.dart';
import '../support/read_page.dart' show textOfRead;
import '../support/system.dart';
import 'chat_pages_test.dart' show kestrelsOtherPages;
import 'reopen_view_test.dart' show clickReopen;

// A list of pages in three styles, pictured (design page 15, v2; pages.md,
// Three styles, one button, One style everywhere and A page's picture): the
// style button in the panel's head, its icon the style and its tip the next;
// the list as it was, the rows led by their pictures, and the gallery, two a
// line docked and as many as fit given the window; each picture the app's
// theme's, fading in as it comes; the style the server keeps, through a
// Reopen, the phone's apart; and a Markdown page opened as any page.

/// The style button, in the panel's head or the phone's bar.
Finder get styleButton => find.byType(PagesStyleButton);

/// What the style button's icon draws.
GlyphData styleIcon(WidgetTester tester) => tester
    .widget<IconButtonGhost>(
      find.descendant(of: styleButton, matching: find.byType(IconButtonGhost)),
    )
    .glyph;

/// What the style button's tip says.
String styleTip(WidgetTester tester) => tester
    .widget<Tip>(find.descendant(of: styleButton, matching: find.byType(Tip)))
    .tip!;

/// Clicks the style button, and waits out the list's cross-fade and its
/// pictures' coming.
Future<void> turnStyle(WidgetTester tester) async {
  await tester.tap(styleButton);
  await letPageSettle(tester);
}

/// The pictures the list of pages shows.
Finder get picturesListed =>
    find.descendant(of: pagesList, matching: find.byType(PagePicture));

/// The list's rows' icons, which only its list style draws.
Finder get rowIcons =>
    find.descendant(of: pagesList, matching: findGlyph(Glyphs.web));

/// The pictures' images, once they come.
Finder get pictureImages =>
    find.descendant(of: picturesListed, matching: find.byType(Image));

/// Which picture each picture the list shows is, in its order: its page's
/// topic and its theme, as `decisions-page light`.
List<String> picturesShown(WidgetTester tester) => [
  for (final image in tester.widgetList<Image>(pictureImages))
    switch (image.image) {
      ResizeImage(imageProvider: MemoryImage(:final bytes)) => nameOf(bytes),
      final other => 'a picture of $other',
    },
];

/// Which of [Pictured]'s pictures [bytes] are.
String nameOf(Uint8List bytes) {
  for (final page in Pictured.pages) {
    if (identical(Pictured.light[page.id], bytes)) return '${page.topic} light';
    if (identical(Pictured.dark[page.id], bytes)) return '${page.topic} dark';
  }
  return 'another picture';
}

/// [page]'s tile in the gallery, by its title.
Finder tileOf(AgentPage page) =>
    find.descendant(of: pagesList, matching: find.text(page.titleLabel));

/// [page]'s view as its agent's reply to Pages' note on it shows it, which
/// takes it to Waiting on you.
AgentPageView settledReplied(AgentPage page) => AgentPageView(
  page: page.id,
  version: page.latestVersion,
  file: page.file,
  thread: [PagesPage.note, PagesPage.reply],
);

/// The file each tile or pictured row of the list shows under its title, as
/// it is drawn, top to bottom.
List<String> filesShown(WidgetTester tester) => [
  for (final line in tester.widgetList<Text>(
    find.descendant(
      of: find.descendant(of: pagesList, matching: find.byType(MiddleCut)),
      matching: find.byType(Text),
    ),
  ))
    line.data!,
];

/// The gallery's column in Pages.
Finder get galleryColumn =>
    find.descendant(of: pagesList, matching: find.byType(GlideColumn));

/// A backend that takes the first style it's sent only once [first]
/// completes, as one held up on its way, and every later one at once.
class _FirstStyleLate extends FakeBackend {
  final first = Completer<void>();
  var _sent = 0;

  @override
  Future<void> keepPagesStyle(PagesStyle style, {required bool phone}) async {
    if (_sent++ == 0) await first.future;
    await super.keepPagesStyle(style, phone: phone);
  }
}

/// How many pictures stand side by side in each line the list shows them
/// in, from its top.
List<int> picturesALine(WidgetTester tester) {
  final tops = <double, int>{};
  for (final box in tester.renderObjectList<RenderBox>(picturesListed)) {
    final top = box.localToGlobal(Offset.zero).dy.roundToDouble();
    tops[top] = (tops[top] ?? 0) + 1;
  }
  return [for (final top in tops.keys.toList()..sort()) tops[top]!];
}

void main() {
  group("Given Design pages' pages pictured light and dark, on the desktop,", () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = Pictured.backend();
      web = FakePageWeb();
    });

    testWidgets(
      'when Pages is clicked, '
      "then its head's style button shows the list's icon, its tip naming Pictures.",
      (tester) async {
        await startWithPage(tester, backend, web);

        await openPages(tester);

        expect(
          (icon: styleIcon(tester), tip: styleTip(tester)),
          (icon: Glyphs.list, tip: 'Pictures'),
        );
      },
    );

    testWidgets('when Pages is clicked, '
        'then its rows show no picture, each with its icon.', (tester) async {
      await startWithPage(tester, backend, web);

      await openPages(tester);

      expect(
        (
          pictures: picturesListed.evaluate().length,
          icons: rowIcons.evaluate().length,
        ),
        (pictures: 0, icons: 3),
      );
    });

    testWidgets('when Pages is clicked and its style button clicked, '
        "then each row is led by its page's light picture.", (tester) async {
      await startWithPage(tester, backend, web);
      await openPages(tester);

      await turnStyle(tester);

      expect(picturesShown(tester), [
        'decisions-page light',
        'state light',
        'team light',
      ]);
      expect(rowIcons, findsNothing);
    });

    testWidgets('when Pages is clicked and its style button clicked, '
        "then the button shows the rows' icon, its tip naming Gallery.", (
      tester,
    ) async {
      await startWithPage(tester, backend, web);
      await openPages(tester);

      await turnStyle(tester);

      expect(
        (icon: styleIcon(tester), tip: styleTip(tester)),
        (icon: Glyphs.rows, tip: 'Gallery'),
      );
    });

    testWidgets('when Pages is turned to pictures, closed and opened again, '
        'then its pictures show with none asked for again (A729).', (
      tester,
    ) async {
      await startWithPage(tester, backend, web);
      await openPages(tester);
      await turnStyle(tester);
      await closeSidePanel(tester);
      backend.picturesAsked.clear();

      await openPages(tester);

      expect(
        (
          shown: picturesShown(tester).length,
          asked: backend.picturesAsked.length,
        ),
        (shown: 3, asked: 0),
      );
    });

    testWidgets(
      "when Pages is clicked, kestrel's other pages opened and its style button clicked twice, "
      "then each group shows as a gallery, kestrel's six other pages two pictures a line.",
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);
        await tester.tap(kestrelsOtherPages);
        await letPageSettle(tester);

        await turnStyle(tester);
        await turnStyle(tester);

        expect(picturesALine(tester), [1, 1, 1, 2, 2, 2]);
      },
    );

    testWidgets('when Pages is clicked and its style button clicked twice, '
        "then each tile shows its page's file under its title.", (
      tester,
    ) async {
      await startWithPage(tester, backend, web);
      await openPages(tester);

      await turnStyle(tester);
      await turnStyle(tester);

      expect(filesShown(tester), [
        'design/decisions/index.html',
        'design/state/index.html',
        'design/team/index.html',
      ]);
    });

    testWidgets('when Pages is clicked and its style button clicked twice, '
        "then the button shows the gallery's icon, its tip naming List.", (
      tester,
    ) async {
      await startWithPage(tester, backend, web);
      await openPages(tester);

      await turnStyle(tester);
      await turnStyle(tester);

      expect(
        (icon: styleIcon(tester), tip: styleTip(tester)),
        (icon: Glyphs.grid, tip: 'List'),
      );
    });

    testWidgets(
      'when Pages is clicked and its style button clicked three times, '
      'then its rows show no picture again, its tip naming Pictures.',
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);

        await turnStyle(tester);
        await turnStyle(tester);
        await turnStyle(tester);

        expect(
          (
            pictures: picturesListed.evaluate().length,
            icons: rowIcons.evaluate().length,
            tip: styleTip(tester),
          ),
          (pictures: 0, icons: 3, tip: 'Pictures'),
        );
      },
    );

    testWidgets(
      'when Pages is clicked and its style button clicked twice, '
      "then the server keeps the gallery as the desktop's style, the phone's left as it was.",
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);

        await turnStyle(tester);
        await turnStyle(tester);

        expect(backend.pagesStyles, {false: PagesStyle.gallery});
      },
    );

    testWidgets(
      'when Pages is clicked and its style button clicked, '
      "then each picture is decoded at about the size it's drawn, not at its own 1,280.",
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);

        await turnStyle(tester);
        await decodePictures(tester);

        final drawn =
            tester.getSize(picturesListed.first).width *
            tester.view.devicePixelRatio;
        final decoded = tester
            .widget<RawImage>(
              find.descendant(
                of: picturesListed.first,
                matching: find.byType(RawImage),
              ),
            )
            .image!
            .width;
        expect(
          (
            atLeastDrawn: decoded >= drawn,
            withinAStep: decoded - drawn < PagePicture.decodeStep,
          ),
          (atLeastDrawn: true, withinAStep: true),
        );
      },
    );

    testWidgets(
      'when Pages is turned to pictures and the decisions page picked from it, '
      "then the panel's head has no style button.",
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);
        await turnStyle(tester);

        await tester.tap(find.text('Decisions page · v2 · 2 questions'));
        await letPageSettle(tester);

        expect(
          (
            page: find.byType(PagePane).evaluate().length,
            button: styleButton.evaluate().length,
          ),
          (page: 1, button: 0),
        );
      },
    );

    testWidgets('when Pages is clicked and the decisions page picked from it, '
        'then halfway through, the style button shows in part.', (
      tester,
    ) async {
      await startWithPage(tester, backend, web);
      await openPages(tester);

      await tester.tap(find.text('Decisions page · v2 · 2 questions'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(opacityOf(tester, styleButton), inExclusiveRange(0, 1));
    });

    testWidgets(
      'when Pages is clicked and its style button clicked, '
      'then halfway through, the list and its pictures both show, each in part.',
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);

        await tester.tap(styleButton);
        await tester.pump();
        await tester.pump(midMotion);

        expect([
          opacityOf(tester, rowIcons.first),
          opacityOf(tester, picturesListed.first),
        ], everyElement(inExclusiveRange(0, 1)));
      },
    );

    group('and the server picturing them only as they are first asked for,', () {
      setUp(() => backend.picturesWait = true);

      testWidgets(
        'when Pages is clicked and its style button clicked, '
        "then by motion.md's limit its rows stand whole where their pictures will come, the list gone.",
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPages(tester);

          await tester.tap(styleButton);
          await tester.pump();
          final moved = await settle(tester);

          expect(
            (
              inTime: moved <= motionLimit,
              icons: rowIcons.evaluate().length,
              shown: opacityOf(tester, picturesListed.first),
            ),
            (inTime: true, icons: 0, shown: 1.0),
          );
        },
      );

      testWidgets('when Pages is turned to pictures and the pictures come, '
          'then halfway through their coming, they show in part.', (
        tester,
      ) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);
        await turnStyle(tester);
        final before = pictureImages.evaluate().length;

        backend.picture();
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);

        final coming = opacityOf(tester, pictureImages.first);
        expect(
          (before: before, inPart: coming > 0 && coming < 1),
          (before: 0, inPart: true),
        );
      });

      testWidgets('when Pages is turned to pictures and the pictures come, '
          "then by motion.md's limit they show whole.", (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);
        await turnStyle(tester);

        // The frame they come in, and the one their fade starts in.
        backend.picture();
        await tester.pump();
        await tester.pump();
        final moved = await settle(tester);

        expect(
          (
            inTime: moved <= motionLimit,
            shown: opacityOf(tester, pictureImages.first),
          ),
          (inTime: true, shown: 1.0),
        );
      });
    });

    testWidgets('when a Markdown page of Design pages is picked from Pages, '
        'then the app draws it as you read it (A756).', (tester) async {
      final threads = AgentPage(
        id: const PageId(30),
        project: Projects.kestrel.id,
        topic: 'threads-doc',
        chat: PagesPage.chat.id,
        file: 'docs/features/threads.md',
        latestVersion: 1,
        openedAt: DateTime(2026, 11, 6, 9),
        title: "A chat's threads",
      );
      backend
        ..agentPages = [...backend.agentPages, threads]
        ..publishPage(
          threads.id,
          const AgentPageView(
            page: PageId(30),
            version: 1,
            file: 'docs/features/threads.md.html',
          ),
        )
        ..setPageFile(
          threads.id,
          1,
          threads.file,
          utf8.encode("# A chat's threads\n\nEach thread has its own card.\n"),
        );
      await startWithPage(tester, backend, web);
      await openPages(tester);

      await tester.tap(find.text("A chat's threads · v1"));
      await letPageSettle(tester);

      expect(textOfRead('Each thread has its own card.'), findsOneWidget);
    });
  });

  group(
    "Given Design pages' pages pictured light and dark, on the desktop 1,600 wide,",
    () {
      late FakeBackend backend;

      setUp(() => backend = Pictured.backend());

      testWidgets(
        "when Pages is turned to a gallery, given the window and kestrel's other pages opened, "
        "then kestrel's six other pages show five pictures a line.",
        (tester) async {
          await startWithPage(
            tester,
            backend,
            FakePageWeb(),
            size: const Size(1600, 900),
          );
          await openPages(tester);
          await turnStyle(tester);
          await turnStyle(tester);

          containerOf(tester).read(sidePanelProvider.notifier).expand();
          await letPageSettle(tester);
          await tester.ensureVisible(kestrelsOtherPages);
          await letPageSettle(tester);
          await tester.tap(kestrelsOtherPages);
          await letPageSettle(tester);

          expect(picturesALine(tester), [1, 1, 1, 5, 1]);
        },
      );

      testWidgets('when Pages is turned to pictures and given the window, '
          "then its rows keep to a reading width in the window's middle.", (
        tester,
      ) async {
        await startWithPage(
          tester,
          backend,
          FakePageWeb(),
          size: const Size(1600, 900),
        );
        await openPages(tester);
        await turnStyle(tester);

        containerOf(tester).read(sidePanelProvider.notifier).expand();
        await letPageSettle(tester);

        final panel = tester.getRect(pagesList);
        final rows = tester.getRect(
          find
              .descendant(of: pagesList, matching: find.byType(ListRowGround))
              .first,
        );
        expect(
          (
            centred: (rows.center.dx - panel.center.dx).abs() < 1,
            readingWide: rows.width == pagesReadingWidth,
          ),
          (centred: true, readingWide: true),
        );
      });

      testWidgets('when Pages is turned to pictures and given the window, '
          "then each row's picture is larger than it was docked.", (
        tester,
      ) async {
        await startWithPage(
          tester,
          backend,
          FakePageWeb(),
          size: const Size(1600, 900),
        );
        await openPages(tester);
        await turnStyle(tester);
        final docked = tester.getSize(picturesListed.first).width;

        containerOf(tester).read(sidePanelProvider.notifier).expand();
        await letPageSettle(tester);

        expect(tester.getSize(picturesListed.first).width, greaterThan(docked));
      });
    },
  );

  group(
    "Given Design pages' pages pictured light and dark, on the desktop in the dark theme,",
    () {
      testWidgets('when Pages is clicked and its style button clicked, '
          "then each row is led by its page's dark picture.", (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startWithPage(tester, Pictured.backend(), FakePageWeb());
        await openPages(tester);

        await turnStyle(tester);

        expect(picturesShown(tester), [
          'decisions-page dark',
          'state dark',
          'team dark',
        ]);
      });
    },
  );

  group(
    "Given the server keeps the gallery as the desktop's style, and Design pages' pages pictured,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = Pictured.backend();
        backend.pagesStyles[false] = PagesStyle.gallery;
      });

      testWidgets(
        'when Pages is clicked on the desktop, '
        "then its pages show as a gallery, the button showing the gallery's icon.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await openPages(tester);

          expect(picturesALine(tester), [1, 1, 1]);
          expect(styleIcon(tester), Glyphs.grid);
        },
      );

      testWidgets(
        'when Pages is opened on the phone, '
        "then its rows show no picture, as the phone's own style is a list.",
        (tester) async {
          await startPhoneWithPage(tester, backend, FakePageWeb());
          await showChat(tester, PagesPage.chat.id);

          await goThrough(tester, PanelKind.pages);

          expect(picturesListed, findsNothing);
        },
      );

      testWidgets(
        "when Pages is clicked and its agent's reply comes in Where things stand's n1, "
        "then its tile glides up beside the decisions page's, on its way midway and there by motion.md's limit.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPages(tester);
          final tile = tileOf(KestrelPages.state);
          final from = tester.getTopLeft(tile);

          backend.tellPage(KestrelPages.state.id, KestrelPages.stateReplied);
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(tile);
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(tile);
          await letPageSettle(tester);

          expect(midway.dy, inExclusiveRange(atLimit.dy, from.dy));
          expect(midway.dx, inExclusiveRange(from.dx, atLimit.dx));
          expect(atLimit, tester.getTopLeft(tile));
        },
      );
    },
  );

  group(
    "Given Finding your way, Chat bubbles and lines and Avatar motion settled in Pages' chat, and the server keeping the gallery as the desktop's style,",
    () {
      final navigation = Pictured.more[0].copyWith(chat: PagesPage.chat.id);
      final chat = Pictured.more[1].copyWith(chat: PagesPage.chat.id);
      final avatars = Pictured.more[2].copyWith(chat: PagesPage.chat.id);
      late FakeBackend backend;

      setUp(() {
        backend = Pictured.settled([navigation, chat, avatars]);
        backend.pagesStyles[false] = PagesStyle.gallery;
      });

      testWidgets(
        'when Pages is clicked and a reply takes Finding your way, alone on its second line, to Waiting on you, '
        'then its tile starts its glide where it was drawn.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPages(tester);
          final tile = tileOf(navigation);
          final from = tester.getTopLeft(tile);

          backend.tellPage(navigation.id, settledReplied(navigation));
          await deliver(tester);
          final started = tester.getTopLeft(tile);
          await letPageSettle(tester);

          expect(started, from);
        },
      );

      testWidgets(
        'when Pages is clicked and a reply takes Avatar motion, first on the first line, to Waiting on you, '
        'then Finding your way, under it, starts its glide up where it was drawn.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPages(tester);
          final tile = tileOf(navigation);
          final from = tester.getTopLeft(tile);

          backend.tellPage(avatars.id, settledReplied(avatars));
          await deliver(tester);
          final started = tester.getTopLeft(tile);
          await letPageSettle(tester);

          expect(started, from);
        },
      );

      testWidgets(
        'when Pages is clicked and Avatar motion, first on the first line, is dropped, '
        "then Chat bubbles and lines' tile glides into its place as it folds, on its way midway and there by motion.md's limit.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPages(tester);
          final tile = tileOf(chat);
          final from = tester.getTopLeft(tile);

          agentDrops(
            backend,
            avatars,
            withdrew: const [],
            at: DateTime(2026, 11, 22, 9),
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(tile);
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(tile);
          await letPageSettle(tester);

          expect(midway.dx, inExclusiveRange(atLimit.dx, from.dx));
          expect(atLimit, tester.getTopLeft(tile));
        },
      );

      testWidgets(
        'when Pages is clicked and Finding your way, alone on its second line, is dropped, '
        "then the gallery's foot rises as it folds, on its way midway and there by motion.md's limit.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPages(tester);
          final from = tester.getSize(galleryColumn).height;

          agentDrops(
            backend,
            navigation,
            withdrew: const [],
            at: DateTime(2026, 11, 22, 9),
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = tester.getSize(galleryColumn).height;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getSize(galleryColumn).height;
          await letPageSettle(tester);

          expect(midway, inExclusiveRange(atLimit, from));
          expect(atLimit, tester.getSize(galleryColumn).height);
        },
      );
    },
  );

  group(
    "Given the system turns animations off, Finding your way, Chat bubbles and lines and Avatar motion settled in Pages' chat, and the server keeping the gallery as the desktop's style,",
    () {
      testWidgets(
        'when Pages is clicked and Avatar motion, first on the first line, is dropped, '
        "then one frame takes Chat bubbles and lines' tile to its place, and nothing moves.",
        (tester) async {
          setReducedMotion(tester);
          final navigation = Pictured.more[0].copyWith(chat: PagesPage.chat.id);
          final chat = Pictured.more[1].copyWith(chat: PagesPage.chat.id);
          final avatars = Pictured.more[2].copyWith(chat: PagesPage.chat.id);
          final backend = Pictured.settled([navigation, chat, avatars]);
          backend.pagesStyles[false] = PagesStyle.gallery;
          await startWithPage(tester, backend, FakePageWeb());
          await openPages(tester);
          final place = tester.getTopLeft(tileOf(avatars));

          agentDrops(
            backend,
            avatars,
            withdrew: const [],
            at: DateTime(2026, 11, 22, 9),
          );
          await deliver(tester);
          await tester.pump();

          expect(
            (
              at: tester.getTopLeft(tileOf(chat)),
              moving: tester.hasRunningAnimations,
            ),
            (at: place, moving: false),
          );
        },
      );
    },
  );

  group(
    "Given the server keeps pictures as the phone's style and the gallery as the desktop's, and Design pages' pages pictured,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = Pictured.backend();
        backend.pagesStyles.addAll({
          true: PagesStyle.pictures,
          false: PagesStyle.gallery,
        });
      });

      testWidgets(
        'when Pages is opened on the phone and the phone turned sideways, '
        "then its style button still shows the phone's pictures' icon.",
        (tester) async {
          await startPhoneWithPage(tester, backend, FakePageWeb());
          await showChat(tester, PagesPage.chat.id);
          await goThrough(tester, PanelKind.pages);

          setWindowSize(tester, phoneDrawing.flipped);
          await letPageSettle(tester);

          expect(styleIcon(tester), Glyphs.rows);
        },
      );

      testWidgets(
        "when Pages is clicked on the desktop and the window narrowed to the phone's width, "
        "then its style button still shows the desktop's gallery icon.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPages(tester);

          setWindowSize(tester, phoneDrawing);
          await letPageSettle(tester);

          expect(styleIcon(tester), Glyphs.grid);
        },
      );
    },
  );

  group(
    'Given a desktop whose first style the server takes only after the next,',
    () {
      test('when its style is turned twice, '
          'then the server keeps the gallery, the last one chosen.', () async {
        final backend = _FirstStyleLate();
        final container = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(backend)],
        );
        addTearDown(container.dispose);
        final style = container.read(pagesStyleProvider(false).notifier);
        await pumpEventQueue();

        style
          ..turn()
          ..turn();
        await pumpEventQueue();
        backend.first.complete();
        await pumpEventQueue();

        expect(backend.pagesStyles, {false: PagesStyle.gallery});
      });
    },
  );

  testWidgets(
    "Given the system turns animations off, and the server keeps the gallery as the desktop's style, "
    "when Pages is clicked and its agent's reply comes in Where things stand's n1, "
    "then one frame takes its tile beside the decisions page's, and nothing moves.",
    (tester) async {
      setReducedMotion(tester);
      final backend = Pictured.backend();
      backend.pagesStyles[false] = PagesStyle.gallery;
      await startWithPage(tester, backend, FakePageWeb());
      await openPages(tester);

      backend.tellPage(KestrelPages.state.id, KestrelPages.stateReplied);
      await deliver(tester);
      await tester.pump();

      expect(
        (
          beside:
              tester.getTopLeft(tileOf(KestrelPages.state)).dy ==
              tester.getTopLeft(tileOf(KestrelPages.decisions)).dy,
          moving: tester.hasRunningAnimations,
        ),
        (beside: true, moving: false),
      );
    },
  );

  group(
    "Given Design pages' pages pictured, in a desktop window with another build installed,",
    () {
      late FakeBackend backend;
      late FakeInstall install;

      setUp(() {
        backend = Pictured.backend();
        install = FakeInstall(build: 'b2');
      });

      testWidgets(
        'when Pages is turned to a gallery, Reopen is clicked and the app it starts comes up, '
        'then its Pages shows the gallery again.',
        (tester) async {
          await startWithPage(
            tester,
            backend,
            FakePageWeb(),
            frame: FakeFrame(),
            overrides: runningBuild('b1', install: install),
          );
          await openPages(tester);
          await turnStyle(tester);
          await turnStyle(tester);

          final args = await clickReopen(tester, install);
          await startReopened(
            tester,
            args,
            backend: backend,
            frame: FakeFrame(),
            web: FakePageWeb(),
          );

          expect(picturesALine(tester), [1, 1, 1]);
          expect(styleIcon(tester), Glyphs.grid);
        },
      );
    },
  );

  group("Given Design pages' pages pictured light and dark, on the phone,", () {
    late FakeBackend backend;

    setUp(() => backend = Pictured.backend());

    testWidgets(
      'when its Pages is opened and the style button in its bar clicked, '
      "then each row is led by its page's light picture.",
      (tester) async {
        await startPhoneWithPage(tester, backend, FakePageWeb());
        await showChat(tester, PagesPage.chat.id);
        await goThrough(tester, PanelKind.pages);

        await turnStyle(tester);

        expect(picturesShown(tester), [
          'decisions-page light',
          'state light',
          'team light',
        ]);
      },
    );

    testWidgets(
      'when its Pages is opened and the style button in its bar clicked, '
      "then each row shows its page's file under its title.",
      (tester) async {
        await startPhoneWithPage(tester, backend, FakePageWeb());
        await showChat(tester, PagesPage.chat.id);
        await goThrough(tester, PanelKind.pages);

        await turnStyle(tester);

        expect(filesShown(tester), [
          'design/decisions/index.html',
          'design/state/index.html',
          'design/team/index.html',
        ]);
      },
    );

    testWidgets(
      'when its Pages is opened and the style button in its bar clicked twice, '
      "then each tile shows its page's file under its title, its folder cut in its middle.",
      (tester) async {
        await startPhoneWithPage(tester, backend, FakePageWeb());
        await showChat(tester, PagesPage.chat.id);
        await goThrough(tester, PanelKind.pages);

        await turnStyle(tester);
        await turnStyle(tester);

        expect(filesShown(tester), [
          allOf(
            startsWith('design/deci'),
            contains('…'),
            endsWith('/index.html'),
          ),
          'design/state/index.html',
          'design/team/index.html',
        ]);
      },
    );

    testWidgets(
      'when its Pages is opened and the style button in its bar clicked, '
      "then the server keeps pictures as the phone's style, the desktop's left as it was.",
      (tester) async {
        await startPhoneWithPage(tester, backend, FakePageWeb());
        await showChat(tester, PagesPage.chat.id);
        await goThrough(tester, PanelKind.pages);

        await turnStyle(tester);

        expect(backend.pagesStyles, {true: PagesStyle.pictures});
      },
    );
  });

  group(
    "Given the system turns animations off, and Design pages' pages pictured, on the desktop,",
    () {
      testWidgets('when Pages is clicked and its style button clicked, '
          'then in the next frame its pictures stand whole, the list gone.', (
        tester,
      ) async {
        setReducedMotion(tester);
        await startWithPage(tester, Pictured.backend(), FakePageWeb());
        await openPages(tester);

        await tester.tap(styleButton);
        await tester.pump();

        expect(
          (
            shown: opacityOf(tester, picturesListed.first),
            icons: rowIcons.evaluate().length,
          ),
          (shown: 1.0, icons: 0),
        );
      });

      testWidgets('when Pages is turned to pictures, '
          'then each picture stands whole in the frame it comes in.', (
        tester,
      ) async {
        setReducedMotion(tester);
        await startWithPage(tester, Pictured.backend(), FakePageWeb());
        await openPages(tester);

        await tester.tap(styleButton);
        await tester.pump();
        await tester.pump();

        expect(opacityOf(tester, pictureImages.first), 1.0);
      });
    },
  );
}
