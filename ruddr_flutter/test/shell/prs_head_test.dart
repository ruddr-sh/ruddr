import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart' show RenderBox, RenderParagraph;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/collaborators_list.dart';
import 'package:ruddr_flutter/src/shell/project_prs.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/giving_head.dart';
import 'package:ruddr_flutter/src/widgets/github_face.dart';
import 'package:ruddr_flutter/src/widgets/switch_band.dart';

import '../support/app.dart' show mouseIn;
import '../support/keys.dart' show tipSays;
import '../support/phone.dart' show setWindowSize;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';

// A project's PRs head gives way in a narrow window as Code's does (A385;
// L482; look.md, *Tabs*): what comes after its name first, then its
// lanes' switch's tabs' sides, then the Collaborators list, which turns to
// its glyph at once, the room it leaves going back to the others, then the
// name, which ends in …; where even that can't hold them, the switch
// stands in a band of its own over the lane, on its rows' edge. Nothing in
// it ever overlaps or stands past its end. harbor's head reads PRs, then
// "harbor · harbor-dev/harbor", its switch, Collaborators 27 and
// Community 48, and the Collaborators list at its end.

/// The PRs view's head.
Finder get prsHead => find.byType(GivingHead);

/// What [finder] finds in the PRs view's head.
Finder inPrsHead(Finder finder) =>
    find.descendant(of: prsHead, matching: finder);

/// The Collaborators list as its glyph alone.
Finder get collaboratorsGlyph => find.byWidgetPredicate(
  (widget) =>
      widget is IconButtonGhost && widget.label == CollaboratorsButton.label,
);

/// Whether the one line [text] finds ends in … where its whole words
/// don't fit.
bool endsCut(WidgetTester tester, Finder text) =>
    tester.renderObject<RenderParagraph>(text).didExceedMaxLines;

/// What in the PRs head gave way: what comes after its name, its lanes'
/// tabs' sides, narrower than whole beside its name, the Collaborators
/// list, as its glyph alone, and its name; and whether its switch stands
/// under it, in a band of its own.
({bool detail, bool tabs, bool glyph, bool name, bool switchUnder}) gaveWay(
  WidgetTester tester,
) {
  final tabs = inPrsHead(find.byType(PullRequestLaneSwitch));
  final glyph = inPrsHead(collaboratorsGlyph);
  return (
    detail: endsCut(tester, inPrsHead(find.text('harbor · harbor-dev/harbor'))),
    tabs:
        tabs.evaluate().isNotEmpty &&
        tester.getSize(tabs).width <
            tester
                    .renderObject<RenderBox>(tabs)
                    .getMaxIntrinsicWidth(double.infinity) -
                precisionErrorTolerance,
    glyph:
        glyph.evaluate().isNotEmpty &&
        tester.getSize(inPrsHead(find.byType(CollaboratorsButton))).width <=
            tester.getSize(glyph).width + precisionErrorTolerance,
    name: endsCut(tester, inPrsHead(find.text('PRs'))),
    switchUnder: find
        .descendant(
          of: find.byType(SwitchBand),
          matching: find.byType(PullRequestLaneSwitch),
        )
        .evaluate()
        .isNotEmpty,
  );
}

/// Where the parts of the PRs head that stand in it overlap the next, or
/// stand past the head, each as "PRs over the switch" or "the
/// Collaborators list past the head": none where each stands inside it,
/// apart from the next, in their order: PRs, its switch and the
/// Collaborators list.
List<String> overlapsIn(WidgetTester tester) {
  final head = tester.getRect(prsHead).inflate(precisionErrorTolerance);
  final parts = [
    ('PRs', inPrsHead(find.text('PRs'))),
    ('the switch', inPrsHead(find.byType(PullRequestLaneSwitch))),
    ('the Collaborators list', inPrsHead(find.byType(CollaboratorsButton))),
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

void main() {
  group("Given harbor on GitHub as harbor-dev/harbor, with page 98's PRs,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborPulls.backend(HarborPulls.all));

    testWidgets('when its PRs show in a window 1280 wide, '
        'then nothing in its head gives way.', (tester) async {
      await startOnHarbor(tester, backend);

      setWindowSize(tester, const Size(1280, 800));
      await waitOutMotion(tester);

      expect(gaveWay(tester), (
        detail: false,
        tabs: false,
        glyph: false,
        name: false,
        switchUnder: false,
      ));
    });

    testWidgets('when the window narrows to 1000 wide, '
        'then what comes after its name alone gives way.', (tester) async {
      await startOnHarbor(tester, backend);

      setWindowSize(tester, const Size(1000, 800));
      await waitOutMotion(tester);

      expect(gaveWay(tester), (
        detail: true,
        tabs: false,
        glyph: false,
        name: false,
        switchUnder: false,
      ));
    });

    testWidgets('when the window narrows to 916 wide, '
        "then its tabs' sides narrow too, the Collaborators list whole.", (
      tester,
    ) async {
      await startOnHarbor(tester, backend);

      setWindowSize(tester, const Size(916, 800));
      await waitOutMotion(tester);

      expect(gaveWay(tester), (
        detail: true,
        tabs: true,
        glyph: false,
        name: false,
        switchUnder: false,
      ));
    });

    testWidgets(
      'when the window narrows to 860 wide, '
      "then the Collaborators list is its glyph alone, its tabs' sides whole again in the room it leaves.",
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(860, 800));
        await waitOutMotion(tester);

        expect(gaveWay(tester), (
          detail: true,
          tabs: false,
          glyph: true,
          name: false,
          switchUnder: false,
        ));
      },
    );

    testWidgets(
      'when the window narrows to 860 wide and the pointer rests on the Collaborators list, '
      'then its tip says Collaborators list.',
      (tester) async {
        await startOnHarbor(tester, backend);
        final mouse = await mouseIn(tester);

        setWindowSize(tester, const Size(860, 800));
        await waitOutMotion(tester);
        await mouse.moveTo(tester.getCenter(inPrsHead(collaboratorsGlyph)));
        await tester.pump();

        expect(
          tipSays(inPrsHead(collaboratorsGlyph), CollaboratorsButton.label),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when the window narrows to 860 wide and you click the Collaborators list, '
      'then its sheet opens.',
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(860, 800));
        await waitOutMotion(tester);
        await tester.tap(inPrsHead(collaboratorsGlyph));
        await waitOutMotion(tester);

        expect(collaboratorsSheet, findsOneWidget);
      },
    );

    testWidgets('when the window narrows to 766 wide, '
        'then its name ends in … too, its switch still beside it.', (
      tester,
    ) async {
      await startOnHarbor(tester, backend);

      setWindowSize(tester, const Size(766, 800));
      await waitOutMotion(tester);

      expect(gaveWay(tester), (
        detail: true,
        tabs: true,
        glyph: true,
        name: true,
        switchUnder: false,
      ));
    });

    testWidgets(
      'when the window narrows to 720 wide, '
      'then its switch stands in a band of its own over the lane, its name and the Collaborators list whole again.',
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(720, 800));
        await waitOutMotion(tester);

        expect(gaveWay(tester), (
          detail: true,
          tabs: false,
          glyph: false,
          name: false,
          switchUnder: true,
        ));
      },
    );

    testWidgets(
      'when the window narrows to 720 wide, '
      "then the band's switch stands on the edge of its heading and of its rows' faces.",
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(720, 800));
        await waitOutMotion(tester);

        final band = find.descendant(
          of: find.byType(SwitchBand),
          matching: find.byType(PullRequestLaneSwitch),
        );
        final face = find.descendant(
          of: prsLane,
          matching: find.byType(GitHubFace),
        );
        expect({
          tester.getTopLeft(inPrsHead(find.text('PRs'))).dx,
          tester.getTopLeft(band).dx,
          tester.getTopLeft(face.first).dx,
        }, hasLength(1));
      },
    );

    testWidgets(
      'when the window narrows to 720 wide and you click Community in the band, '
      "then the lane lists Community's PRs.",
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(720, 800));
        await waitOutMotion(tester);
        await showLane(tester, PullRequestLane.community);
        await waitOutMotion(tester);

        expect(laneRead(tester).take(2), ['#5330', '#4699']);
      },
    );

    testWidgets(
      'when the window narrows to 766 wide and you click Community in the head, '
      "then the lane lists Community's PRs.",
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(766, 800));
        await waitOutMotion(tester);
        await tester.tap(
          inPrsHead(
            find.descendant(
              of: find.byType(PullRequestLaneSwitch),
              matching: find.textContaining(PullRequestLane.community.label),
            ),
          ).first,
        );
        await waitOutMotion(tester);

        expect(laneRead(tester).take(2), ['#5330', '#4699']);
      },
    );

    testWidgets(
      'when the window narrows to 640 wide and you click Community in the band, '
      "then the lane lists Community's PRs.",
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(640, 800));
        await waitOutMotion(tester);
        await tester.tap(
          find
              .descendant(
                of: find.byType(SwitchBand),
                matching: find.textContaining(PullRequestLane.community.label),
              )
              .first,
        );
        await waitOutMotion(tester);

        expect(laneRead(tester).take(2), ['#5330', '#4699']);
      },
    );

    testWidgets(
      'when the window narrows to 640 wide, '
      'then the Collaborators list is its glyph alone again, its switch in the band.',
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(640, 800));
        await waitOutMotion(tester);

        expect(gaveWay(tester), (
          detail: true,
          tabs: false,
          glyph: true,
          name: false,
          switchUnder: true,
        ));
      },
    );

    testWidgets(
      "when the window narrows to 600 wide, the narrowest a desktop's is, "
      'then each part of its head stands inside it, apart from the next.',
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(600, 800));
        await waitOutMotion(tester);

        expect(overlapsIn(tester), isEmpty);
      },
    );
  });
}
