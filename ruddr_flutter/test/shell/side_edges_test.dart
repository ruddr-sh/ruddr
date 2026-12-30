import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell.dart' show Shell;
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatArea;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show PageBar, PageMargin;

import '../support/app.dart';
import '../support/builds.dart' show wordsMeasured;
import '../support/decision_fixtures.dart';
import '../support/files_fixtures.dart';
import '../support/issue_beside.dart';
import '../support/issue_threads.dart' show threadsInHead;
import '../support/issues.dart';
import '../support/keys.dart' show pressKey;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/same_threads.dart';
import '../support/semantics.dart';
import '../support/side_lines.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor, showDoorsFiles;
import 'files_test.dart' show socketPathRows;
import 'page_margin_test.dart' show webWith;

// The edges between the chat, Threads' lane and the panel move, and nothing
// else (motion.md, *Side panel*; A794; the owner, 2026-12-30: "It is closing
// and opening back again instead of just moving to its place. Also, the whole
// animation (chat + page + margin panel) adjusting is laggy"): the chat, the
// lane and what the panel holds are each laid out once, at the width they end
// at, and what stands against the window's edge, a page's margin first, stays
// where it is.

/// What Design pages' agent said last, a line of its own each.
final _said = [
  for (var berth = 1; berth <= 5; berth++)
    'Berth $berth is free until the tide turns, so the crane beside it holds its load while the harbour master reads the list of all that waits ashore.',
];

/// What two of Design pages' threads are called, a row of its Threads each.
final _rows = [Threaded.pause.topic, Threaded.done.topic];

/// Design pages' decisions page with two notes and a question on it, its chat
/// with threads of its own and [_said].
FakeBackend _backend() => withThreads(
  PagesPage.backend(
    row: PagesPage.page.copyWith(seenVersion: 1),
    view: PagesPage.v1TwoNotes,
    questions: [PagesPage.p9],
    lines: [
      for (final (n, words) in _said.indexed)
        AgentMessage(
          id: 'berth-$n',
          at: DateTime(2026, 11, 6, 14, 30 + n),
          text: words,
        ),
    ],
  ),
);

/// Starts on Design pages in a window [points] of the app's own wide, its pages
/// on [web].
Future<void> _start(
  WidgetTester tester, {
  required double points,
  FakePageWeb? web,
}) => startWithPage(
  tester,
  _backend(),
  web ?? webWith(),
  frame: FakeFrame(),
  size: Size(points * Shell.zoom, 990),
);

/// Clicks [label] in [side]'s head.
Future<void> _click(WidgetTester tester, String label, Finder side) => tester
    .tap(find.descendant(of: side, matching: find.bySemanticsLabel(label)));

const _close = 'Close the panel';

/// Clicks the chat's Threads, which opens its lane.
Future<void> _openLane(WidgetTester tester) =>
    tester.tap(doorTo(PanelKind.threads));

/// Where what [finder] finds starts and ends across the window, to within
/// floating point's error; null for none.
({double left, double right})? _across(WidgetTester tester, Finder finder) {
  if (finder.evaluate().isEmpty) return null;
  final at = tester.getRect(finder);
  double told(double x) => (x * 1000).roundToDouble() / 1000;
  return (left: told(at.left), right: told(at.right));
}

/// Where the margin starts and ends in each frame of a motion.
Future<List<({double left, double right})?>> _marginThrough(
  WidgetTester tester,
) => eachFrame(tester, motionLimit, () => _across(tester, theMargin));

/// Where the edge between the chat and what's beside it stands as a motion sets
/// out and in each of its frames, and the panel's.
Future<({List<double> chat, List<double> panel})> _edgesThrough(
  WidgetTester tester,
) async {
  final window = tester.view.physicalSize.width;
  ({double chat, double panel}) stand() {
    final panel = _across(tester, sidePanel)?.left ?? window;
    return (chat: _across(tester, threadsLane)?.left ?? panel, panel: panel);
  }

  final frames = [stand(), ...await eachFrame(tester, motionLimit, stand)];
  return (
    chat: [for (final frame in frames) frame.chat],
    panel: [for (final frame in frames) frame.panel],
  );
}

/// Matches where an edge stands in each frame, going one way throughout or
/// standing still.
final _goesOneWay = predicate<List<double>>((edges) {
  final steps = [
    for (var frame = 1; frame < edges.length; frame++)
      edges[frame] - edges[frame - 1],
  ];
  return steps.every((step) => step >= 0) || steps.every((step) => step <= 0);
}, 'goes one way');

/// Lets the motion just set out get midway.
Future<void> _midway(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(midMotion);
}

/// Goes through each frame of a motion.
Future<void> _move(WidgetTester tester) =>
    eachFrame(tester, motionLimit, () => null);

/// How many times each of [words] was measured under [under] in the first frame
/// of the motion that [sets] out, and in all its others.
Future<List<Set<int>>> _timesLaid(
  WidgetTester tester,
  List<String> words,
  Future<void> Function() sets, {
  required Finder under,
}) async {
  Set<int> times(List<String> measured) => {
    for (final each in words) measured.where((words) => words == each).length,
  };
  return [
    times(
      await wordsMeasured(() async {
        await sets();
        await tester.pump();
      }, under: under),
    ),
    times(await wordsMeasured(() => _move(tester), under: under)),
  ];
}

/// Each width the page's view was laid out at from [from] on, in turn.
List<int> _pageWidths(FakePageWeb web, {required int from}) {
  final widths = <int>[];
  for (final surface in web.surfaces) {
    for (final size in surface.sizes) {
      widths.add(size.width.round());
    }
  }
  return [
    for (final (n, width) in widths.indexed)
      if (n >= from && (n == from || width != widths[n - 1])) width,
  ];
}

int _laidSoFar(FakePageWeb web) =>
    web.surfaces.fold(0, (count, surface) => count + surface.sizes.length);

void main() {
  readsSemantics();

  group(
    "Given a page and its margin beside Design pages in a window of 1745 points, where Threads' lane takes some of the panel's room,",
    () {
      late FakePageWeb web;

      setUp(() => web = webWith());

      Future<void> show(WidgetTester tester) async {
        await _start(tester, points: 1745, web: web);
        await openPageIn(tester);
        await openThreads(tester);
      }

      testWidgets("when the chat's Threads is clicked, "
          'then the margin stands where it stood in each frame.', (
        tester,
      ) async {
        await show(tester);
        final stood = _across(tester, theMargin);

        await _openLane(tester);
        final frames = await _marginThrough(tester);

        expect(frames, everyElement(stood));
      });

      testWidgets("when the chat's Threads is clicked, "
          "then the chat's lines are laid out in the first frame alone.", (
        tester,
      ) async {
        await show(tester);

        final times = await _timesLaid(
          tester,
          _said,
          () => _openLane(tester),
          under: find.byType(ChatArea),
        );

        expect(times, [
          {1},
          {0},
        ]);
      });

      testWidgets(
        "when the chat's Threads is clicked, "
        "then the page's view is laid out in the first frame alone, narrower.",
        (tester) async {
          await show(tester);
          final before = _pageWidths(web, from: 0).last;
          final laid = _laidSoFar(web);

          await _openLane(tester);
          await tester.pump();
          final first = _pageWidths(web, from: laid);
          await _move(tester);

          expect(first, [lessThan(before)]);
          expect(_pageWidths(web, from: laid), first);
        },
      );

      testWidgets("when the chat's Threads is clicked, "
          "then neither the chat's edge nor the panel's turns back.", (
        tester,
      ) async {
        await show(tester);

        await _openLane(tester);
        final edges = await _edgesThrough(tester);

        expect([edges.chat, edges.panel], everyElement(_goesOneWay));
        expect(edges.chat.last, lessThan(edges.chat.first));
        expect(edges.panel.last, greaterThan(edges.panel.first));
      });

      testWidgets("when Threads' × is clicked, its lane open, "
          'then the margin stands where it stood in each frame.', (
        tester,
      ) async {
        await show(tester);
        final stood = _across(tester, theMargin);
        await goThrough(tester, PanelKind.threads);

        await _click(tester, _close, threadsLane);
        final frames = await _marginThrough(tester);

        expect(frames, everyElement(stood));
      });

      testWidgets("when Threads' × is clicked, its lane open, "
          "then the chat's lines are laid out in the first frame alone.", (
        tester,
      ) async {
        await show(tester);
        await goThrough(tester, PanelKind.threads);

        final times = await _timesLaid(
          tester,
          _said,
          () => _click(tester, _close, threadsLane),
          under: find.byType(ChatArea),
        );

        expect(times, [
          {1},
          {0},
        ]);
      });

      testWidgets("when Threads' × is clicked, its lane open, "
          "then the page's view is laid out in the first frame alone, wider.", (
        tester,
      ) async {
        await show(tester);
        await goThrough(tester, PanelKind.threads);
        final before = _pageWidths(web, from: 0).last;
        final laid = _laidSoFar(web);

        await _click(tester, _close, threadsLane);
        await tester.pump();
        final first = _pageWidths(web, from: laid);
        await _move(tester);

        expect(first, [greaterThan(before)]);
        expect(_pageWidths(web, from: laid), first);
      });

      testWidgets("when Threads' × is clicked, its lane open, "
          "then neither the chat's edge nor the panel's turns back.", (
        tester,
      ) async {
        await show(tester);
        await goThrough(tester, PanelKind.threads);

        await _click(tester, _close, threadsLane);
        final edges = await _edgesThrough(tester);

        expect([edges.chat, edges.panel], everyElement(_goesOneWay));
        expect(edges.chat.last, greaterThan(edges.chat.first));
        expect(edges.panel.last, lessThan(edges.panel.first));
      });

      testWidgets(
        "when Threads' × is clicked, its lane open, and its door again midway, "
        "then the chat's edge and the panel's have gone as much of their way in each frame.",
        (tester) async {
          await show(tester);
          await goThrough(tester, PanelKind.threads);

          await _click(tester, _close, threadsLane);
          await tester.pump();
          await tester.pump(midMotion);
          await _openLane(tester);
          final from = (
            chat: _across(tester, threadsLane)!.left,
            panel: _across(tester, sidePanel)!.left,
          );
          final edges = await _edgesThrough(tester);

          final chatWay = edges.chat.last - from.chat;
          final panelWay = edges.panel.last - from.panel;
          expect(chatWay, isNot(0));
          expect(
            [for (final edge in edges.panel) (edge - from.panel) / panelWay],
            [
              // To the whole pixel each edge stands on.
              for (final edge in edges.chat)
                moreOrLessEquals(
                  (edge - from.chat) / chatWay,
                  epsilon: 1.5 / panelWay.abs(),
                ),
            ],
          );
        },
      );

      testWidgets(
        "when the page's × is clicked, Threads' lane open, "
        'then the margin stands where it stood in each frame until it goes.',
        (tester) async {
          await show(tester);
          final stood = _across(tester, theMargin);
          await goThrough(tester, PanelKind.threads);

          await _click(tester, _close, sidePanel);
          final frames = await _marginThrough(tester);

          expect(frames.nonNulls, everyElement(stood));
          expect(frames.nonNulls.length, greaterThan(2));
        },
      );

      testWidgets("when the page's × is clicked, Threads' lane open, "
          "then the chat's lines are laid out in the first frame alone.", (
        tester,
      ) async {
        await show(tester);
        await goThrough(tester, PanelKind.threads);

        final times = await _timesLaid(
          tester,
          _said,
          () => _click(tester, _close, sidePanel),
          under: find.byType(ChatArea),
        );

        expect(times, [
          {1},
          {0},
        ]);
      });

      testWidgets("when the page's × is clicked, Threads' lane open, "
          "then none of the lane's rows is laid out.", (tester) async {
        await show(tester);
        await goThrough(tester, PanelKind.threads);

        final times = await _timesLaid(
          tester,
          _rows,
          () => _click(tester, _close, sidePanel),
          under: threadsLane,
        );

        expect(times, [
          {0},
          {0},
        ]);
      });

      testWidgets("when Threads' Expand is clicked, its lane open, "
          "then the lane's rows are laid out in the first frame alone.", (
        tester,
      ) async {
        await show(tester);
        await goThrough(tester, PanelKind.threads);

        final times = await _timesLaid(
          tester,
          _rows,
          () => _click(tester, 'Expand', threadsLane),
          under: threadsLane,
        );

        expect(times, [
          {1},
          {0},
        ]);
      });

      testWidgets("when Threads' Expand is clicked, its lane open, "
          "then the chat's lines are not laid out, nor is the page's view.", (
        tester,
      ) async {
        await show(tester);
        await goThrough(tester, PanelKind.threads);
        final laid = _laidSoFar(web);

        final times = await _timesLaid(
          tester,
          _said,
          () => _click(tester, 'Expand', threadsLane),
          under: find.byType(ChatArea),
        );

        expect(times, [
          {0},
          {0},
        ]);
        expect(_laidSoFar(web), laid);
      });

      testWidgets("when Threads' Collapse is clicked, given the window, "
          "then the lane's rows are laid out in the first frame alone.", (
        tester,
      ) async {
        await show(tester);
        await goThrough(tester, PanelKind.threads);
        await _click(tester, 'Expand', threadsLane);
        await letPageSettle(tester);

        final times = await _timesLaid(
          tester,
          _rows,
          () => _click(tester, 'Collapse', threadsLane),
          under: threadsLane,
        );

        expect(times, [
          {1},
          {0},
        ]);
      });

      testWidgets("when Threads' Collapse is clicked, given the window, "
          "then the chat's lines are not laid out, nor is the page's view.", (
        tester,
      ) async {
        await show(tester);
        await goThrough(tester, PanelKind.threads);
        await _click(tester, 'Expand', threadsLane);
        await letPageSettle(tester);
        final laid = _laidSoFar(web);

        final times = await _timesLaid(
          tester,
          _said,
          () => _click(tester, 'Collapse', threadsLane),
          under: find.byType(ChatArea),
        );

        expect(times, [
          {0},
          {0},
        ]);
        expect(_laidSoFar(web), laid);
      });

      testWidgets(
        "when Threads' × is clicked, its lane open, and the page's × midway, "
        "then from there neither the chat's edge nor the panel's turns back.",
        (tester) async {
          await show(tester);
          await goThrough(tester, PanelKind.threads);
          await _click(tester, _close, threadsLane);
          await _midway(tester);

          await _click(tester, _close, sidePanel);
          final edges = await _edgesThrough(tester);

          expect([edges.chat, edges.panel], everyElement(_goesOneWay));
          expect(edges.panel.last, greaterThan(edges.panel.first));
        },
      );

      testWidgets(
        "when Threads' × is clicked, its lane open, and the page's × midway, "
        "then from there the page's view is not laid out.",
        (tester) async {
          await show(tester);
          await goThrough(tester, PanelKind.threads);
          await _click(tester, _close, threadsLane);
          await _midway(tester);
          final laid = _laidSoFar(web);

          await _click(tester, _close, sidePanel);
          await _move(tester);

          expect(_laidSoFar(web), laid);
        },
      );

      testWidgets(
        "when the chat's Threads is clicked, and the page's × midway, "
        "then from there neither the chat's edge nor the panel's turns back.",
        (tester) async {
          await show(tester);
          await _openLane(tester);
          await _midway(tester);

          await _click(tester, _close, sidePanel);
          final edges = await _edgesThrough(tester);

          expect([edges.chat, edges.panel], everyElement(_goesOneWay));
          expect(edges.panel.last, greaterThan(edges.panel.first));
        },
      );

      testWidgets(
        "when the page's × is clicked, Threads' lane open, and Threads' × midway, "
        "then from there neither the chat's edge nor the panel's turns back.",
        (tester) async {
          await show(tester);
          await goThrough(tester, PanelKind.threads);
          await _click(tester, _close, sidePanel);
          await _midway(tester);

          await _click(tester, _close, threadsLane);
          final edges = await _edgesThrough(tester);

          expect([edges.chat, edges.panel], everyElement(_goesOneWay));
          expect(edges.chat.last, greaterThan(edges.chat.first));
        },
      );

      testWidgets(
        "when Threads' × is clicked, its lane open, the page's × midway, and Ctrl+1 pressed before it's out, "
        "then from there neither the chat's edge nor the panel's turns back.",
        (tester) async {
          await show(tester);
          await goThrough(tester, PanelKind.threads);
          await _click(tester, _close, threadsLane);
          await _midway(tester);
          await _click(tester, _close, sidePanel);
          await _midway(tester);

          await pressKey(tester, LogicalKeyboardKey.digit1, ctrl: true);
          final edges = await _edgesThrough(tester);

          expect([edges.chat, edges.panel], everyElement(_goesOneWay));
          expect(edges.panel.last, lessThan(edges.panel.first));
        },
      );

      testWidgets("when the page's Expand is clicked, "
          'then the margin stands where it stood in each frame.', (
        tester,
      ) async {
        await show(tester);
        final stood = _across(tester, theMargin);

        await _click(tester, 'Expand', sidePanel);
        final frames = await _marginThrough(tester);

        expect(frames, everyElement(stood));
      });

      testWidgets("when the page's Expand is clicked, "
          "then the page's view is laid out in the first frame alone, wider.", (
        tester,
      ) async {
        await show(tester);
        final before = _pageWidths(web, from: 0).last;
        final laid = _laidSoFar(web);

        await _click(tester, 'Expand', sidePanel);
        await tester.pump();
        final first = _pageWidths(web, from: laid);
        await _move(tester);

        expect(first, [greaterThan(before)]);
        expect(_pageWidths(web, from: laid), first);
      });

      testWidgets("when the page's Collapse is clicked, given the window, "
          'then the margin stands where it stood in each frame.', (
        tester,
      ) async {
        await show(tester);
        final stood = _across(tester, theMargin);
        await _click(tester, 'Expand', sidePanel);
        await letPageSettle(tester);

        await _click(tester, 'Collapse', sidePanel);
        final frames = await _marginThrough(tester);

        expect(frames, everyElement(stood));
      });

      testWidgets(
        "when the page's Collapse is clicked, given the window, "
        "then the page's view is laid out in the first frame alone, narrower.",
        (tester) async {
          await show(tester);
          await _click(tester, 'Expand', sidePanel);
          await letPageSettle(tester);
          final before = _pageWidths(web, from: 0).last;
          final laid = _laidSoFar(web);

          await _click(tester, 'Collapse', sidePanel);
          await tester.pump();
          final first = _pageWidths(web, from: laid);
          await _move(tester);

          expect(first, [lessThan(before)]);
          expect(_pageWidths(web, from: laid), first);
        },
      );

      testWidgets(
        "when the chat's Threads is clicked under reduced motion, "
        'then the next frame has the chat, the lane, the page and its margin at rest.',
        (tester) async {
          await show(tester);
          setReducedMotion(tester);
          await tester.pump();

          await _openLane(tester);
          await tester.pump();
          List<Object?> stand() => [
            _across(tester, find.byType(ChatArea)),
            _across(tester, threadsLane),
            _across(tester, sidePanel),
            _across(tester, theMargin),
          ];
          final next = stand();
          await letPageSettle(tester);

          expect(next, stand());
          expect(next, everyElement(isNotNull));
        },
      );
    },
  );

  testWidgets(
    'Given a page and its margin beside Design pages in a window of 1600 points, where the lane leaves the panel too narrow for the whole margin, '
    "when the chat's Threads is clicked, "
    "then the margin ends at the window's end in each frame, and its start goes one way.",
    (tester) async {
      await _start(tester, points: 1600);
      await openPageIn(tester);
      await openThreads(tester);
      final stood = _across(tester, theMargin)!;

      await _openLane(tester);
      final frames = [...(await _marginThrough(tester)).nonNulls];

      expect(frames.last.left, greaterThan(stood.left));
      expect([stood.left, for (final frame in frames) frame.left], _goesOneWay);
      expect([
        for (final frame in frames) frame.right,
      ], everyElement(stood.right));
    },
  );

  testWidgets(
    'Given a page with no margin beside Design pages in a window of 1745 points, '
    "when the chat's Threads is clicked, "
    "then neither the chat's edge nor the panel's turns back.",
    (tester) async {
      await _start(tester, points: 1745);
      await openPageIn(tester);

      await _openLane(tester);
      final edges = await _edgesThrough(tester);

      expect([edges.chat, edges.panel], everyElement(_goesOneWay));
    },
  );

  group('Given P8 beside Design pages in a window of 1745 points,', () {
    Future<void> show(WidgetTester tester) async {
      await _start(tester, points: 1745);
      openDecision(tester, DecisionsPage.p8.id);
      await letPageOpen(tester);
    }

    testWidgets("when the chat's Threads is clicked, "
        "then neither the chat's edge nor the panel's turns back.", (
      tester,
    ) async {
      await show(tester);

      await _openLane(tester);
      final edges = await _edgesThrough(tester);

      expect([edges.chat, edges.panel], everyElement(_goesOneWay));
    });

    testWidgets("when Threads' × is clicked, its lane open, "
        "then neither the chat's edge nor the panel's turns back.", (
      tester,
    ) async {
      await show(tester);
      await goThrough(tester, PanelKind.threads);

      await _click(tester, _close, threadsLane);
      final edges = await _edgesThrough(tester);

      expect([edges.chat, edges.panel], everyElement(_goesOneWay));
    });

    testWidgets("when P8's × is clicked, "
        "then the chat's lines are laid out in the first frame alone.", (
      tester,
    ) async {
      await show(tester);

      final times = await _timesLaid(
        tester,
        _said,
        () => _click(tester, _close, sidePanel),
        under: find.byType(ChatArea),
      );

      expect(times, [
        {1},
        {0},
      ]);
    });
  });

  group(
    'Given a page beside Design pages in a window of 3127 points, whose chat stands in a column in the middle of its room,',
    () {
      Future<void> show(WidgetTester tester) async {
        await _start(tester, points: 3127);
        await openPageIn(tester);
      }

      /// Where the last of what the agent said starts across the window.
      double lineStart(WidgetTester tester) =>
          _across(tester, find.text(_said.last, findRichText: true))!.left;

      testWidgets(
        "when the page's × is clicked, "
        'then the column goes one way from where it stood to the new middle.',
        (tester) async {
          await show(tester);
          final stood = lineStart(tester);

          await _click(tester, _close, sidePanel);
          await tester.pump();
          final first = lineStart(tester);
          final starts = await eachFrame(
            tester,
            motionLimit,
            () => lineStart(tester),
          );

          expect(first, stood);
          expect([first, ...starts], _goesOneWay);
          expect(starts.last, greaterThan(stood));
        },
      );

      testWidgets(
        "when the chat's Threads is clicked, "
        'then the column goes one way from where it stood to the new middle.',
        (tester) async {
          await show(tester);
          final stood = lineStart(tester);

          await _openLane(tester);
          await tester.pump();
          final first = lineStart(tester);
          final starts = await eachFrame(
            tester,
            motionLimit,
            () => lineStart(tester),
          );

          expect(first, stood);
          expect([first, ...starts], _goesOneWay);
          expect(starts.last, lessThan(stood));
        },
      );
    },
  );

  testWidgets('Given an issue and its threads beside Release notes, '
      'when its Expand is clicked, '
      "then its margin ends at the window's end in each frame.", (
    tester,
  ) async {
    await startOnReleaseNotes(
      tester,
      backendGiven(HarborIssues.cliFlag, worksOn: HarborAsk.releaseNotes.id),
    );
    await clickOpenIssue(tester);
    await tester.tap(threadsInHead);
    await settle(tester);
    final stood = _across(tester, find.byType(PageMargin))!;

    await tester.tap(inIssueBar('Expand'));
    final frames = await eachFrame(
      tester,
      motionLimit,
      () => _across(tester, find.byType(PageMargin))?.right,
    );

    expect(frames, everyElement(stood.right));
  });

  testWidgets(
    "Given a file and its threads in the Code door of Design pages in a window of 1745 points, "
    "when the chat's Threads is clicked, "
    "then its margin ends at the window's end in each frame.",
    (tester) async {
      await startOnKestrel(
        tester,
        fileWith(const [
          (words: 'Round the corners.', stands: Stands.waiting),
        ], work: CodeWork.rows),
      );
      tester.view.physicalSize = const Size(1745 * Shell.zoom, 990);
      await letPageSettle(tester);
      await openCodeDoor(tester, CodeWork.designPages.id);
      await showDoorsFiles(tester);
      await openInTree(tester, socketPathRows);
      final stood = _across(tester, filesMargin)!;

      await _openLane(tester);
      final frames = await eachFrame(
        tester,
        motionLimit,
        () => _across(tester, filesMargin)?.right,
      );

      expect(frames, everyElement(stood.right));
    },
  );

  testWidgets('Given a review beside Design pages, '
      'when its Expand is clicked, '
      'then its bar goes from edge to edge of the panel in each frame.', (
    tester,
  ) async {
    await startWithReview(tester, ReviewPage.backend(), frame: FakeFrame());
    await openReviewDocked(tester);

    await _click(tester, 'Expand', sidePanel);
    final frames = await eachFrame(tester, motionLimit, () {
      final bar = _across(
        tester,
        find.descendant(of: sidePanel, matching: find.byType(PageBar)),
      )!;
      return bar.right - _across(tester, sidePanel)!.right;
    });

    expect(frames, everyElement(moreOrLessEquals(0, epsilon: .01)));
  });
}
