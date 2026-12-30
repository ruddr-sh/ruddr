// The review measure's scenario (A297; A273's ruling 7; review.md, *Round
// 5*'s *Loading*), which `measure_review.dart` times on the owner's
// Windows and `measure_review_test.dart` counts in flutter_tester: a team's
// review of A225's own diff in this repository (17 files, 49 changes,
// `measure_review_fixture.dart`), its unit A225's folder holding every file,
// on the fake backend, each file's lines held and let come late. Given the
// window, its list on Commits, All changes shows; with [pick], A225's row is
// clicked first, which narrows the review to it where the build has its
// scope (A297), and only shows its patch where it hasn't. The app is driven
// from inside, through the framework's own bindings, never the system's
// input.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show AgentPageView;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart' show UnitStatus;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewList;
import 'package:ruddr_flutter/src/shell/review_state.dart'
    show
        ReviewAllShows,
        ReviewKey,
        reviewPlaceProvider,
        reviewScopedProvider,
        shownOf;
import 'package:ruddr_flutter/src/widgets/chips.dart' show TabFaced;

import '../test/support/fixtures.dart' show Projects;
import '../test/support/review_fixtures.dart';
import '../test/support/state_page_fixtures.dart';

/// The unit whose folder holds the review's every file.
const measuredUnit = 'A225';

/// Its row's words in Units, which [openMeasuredReview] clicks to pick it.
const measuredRow = "A225 A unit's card shows its own steps";

/// The fixture at [path], as `measure_review_fixture.dart` writes it.
Map<String, dynamic> readFixture(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// How many files [fixture] holds, whose lines come one file at a time.
int filesIn(Map<String, dynamic> fixture) => (fixture['files'] as List).length;

/// The team's review of [fixture] on the fake backend: what landed, and
/// unit [measuredUnit]'s folder over it holding each of its files under
/// its own path, its every change in one commit; the files' texts at both
/// ends, sent by their blobs, and their lines sent once each file shows.
FakeBackend measuredBackend(Map<String, dynamic> fixture) {
  String inUnit(String path) => '$measuredUnit/$path';
  final files = [
    for (final file in fixture['files'] as List)
      ReviewFile(
        path: inUnit(file['path'] as String),
        folderKey: measuredUnit,
        folderPath: file['path'] as String,
        status: switch (file['status']) {
          'added' => ReviewFileStatus.added,
          'removed' => ReviewFileStatus.removed,
          _ => ReviewFileStatus.changed,
        },
        changes: [
          for (final change in file['changes'] as List)
            ReviewChange(
              id: inUnit(change['id'] as String),
              oldStart: change['oldStart'] as int,
              oldCount: change['oldCount'] as int,
              newStart: change['newStart'] as int,
              newCount: change['newCount'] as int,
              added: change['added'] as int,
              removed: change['removed'] as int,
              commits: const [TeamReview.a110],
              lines: [
                for (final line in change['lines'] as List)
                  ReviewLine(
                    kind: switch (line['kind']) {
                      'added' => ReviewLineKind.added,
                      'removed' => ReviewLineKind.removed,
                      _ => ReviewLineKind.context,
                    },
                    oldLine: line['old'] as int?,
                    newLine: line['new'] as int?,
                    text: line['text'] as String,
                    commit: line['kind'] == 'context' ? null : TeamReview.a110,
                  ),
              ],
            ),
        ],
      ),
  ];
  final texts = fixture['texts'] as Map<String, dynamic>;
  return FakeBackend(
      chats: [TeamReview.chat, StatePage.reviewer, StatePage.implementer],
      projects: Projects.all,
      threads: {
        TeamReview.chat.id: [TeamReview.card],
      },
      pages: [TeamReview.row],
      // Its notes, none, which its code waits for as well.
      pageViews: const {
        TeamReview.id: AgentPageView(page: TeamReview.id, version: 0, file: ''),
      },
      reviews: {
        TeamReview.id: TeamReview.reviewOf(
          folders: const [
            ReviewFolder(
              key: '',
              name: 'stages',
              branch: 'sync-v2',
              base: TeamReview.base,
              head: TeamReview.landed,
              started: true,
            ),
            ReviewFolder(
              key: measuredUnit,
              name: measuredUnit,
              branch: 'sync-v2',
              base: TeamReview.landed,
              head: TeamReview.a110,
            ),
          ],
          units: const [
            ReviewUnit(
              key: measuredUnit,
              name: measuredUnit,
              title: "A unit's card shows its own steps",
              member: 'implementer',
              reviewer: 'reviewer',
              status: UnitStatus.review,
              round: 6,
            ),
          ],
          files: files,
          commits: [
            ReviewCommit(
              sha: TeamReview.a110,
              key: '$measuredUnit@${TeamReview.a110}',
              folderKey: measuredUnit,
              subject: '$measuredUnit, its patch',
              author: 'implementer',
              at: StatePage.at(17, 0),
              files: [for (final file in files) file.path],
              changes: [
                for (final file in files)
                  for (final change in file.changes) change.id,
              ],
            ),
          ],
        ),
      },
      reviewOpens: {TeamReview.chat.id: TeamReview.row},
      reviewFiles: {
        for (final MapEntry(key: path, value: ends) in texts.entries) ...{
          if ((ends as Map)['head'] case final List head)
            (TeamReview.id, inUnit(path), CodeSide.head): head.cast<String>(),
          if (ends['base'] case final List base)
            (TeamReview.id, inUnit(path), CodeSide.base): base.cast<String>(),
        },
      },
    )
    ..sendsStaged = true
    ..sendsTexts = true;
}

/// Holds each of [backend]'s files' lines until [Held.release] lets the
/// next come, one file at a time, [count] in all.
class Held {
  Held(FakeBackend backend, int count)
    : _held = [for (var at = 0; at < count; at++) Completer<void>()] {
    backend.reviewChangesWait.addAll([for (final one in _held) one.future]);
  }

  final List<Completer<void>> _held;

  /// Lets the next file's lines come.
  void release() {
    for (final one in _held) {
      if (!one.isCompleted) return one.complete();
    }
  }

  /// Lets every file's lines come.
  void releaseAll() {
    for (final one in _held) {
      if (!one.isCompleted) one.complete();
    }
  }
}

/// Every element whose widget [test] takes, laid out.
List<Element> allLaidOut(bool Function(Widget widget) test) {
  final found = <Element>[];
  void visit(Element element) {
    if (test(element.widget)) {
      final box = element.findRenderObject();
      if (box is RenderBox && box.hasSize && box.attached) found.add(element);
    }
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return found;
}

/// Where [element]'s box stands in the window.
Rect rectOf(Element element) {
  final box = element.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// How a click's and a wheel's events reach the app, as the framework
/// takes a pointer's: on the Windows build, as a device's; in
/// flutter_tester, as its test's own, since the live binding it runs
/// `integration_test/` in drops a device's.
typedef SendPointer = void Function(PointerEvent event);

var _pointer = 40;

/// A click at [at], sent by [send], [frame] between its down and its up.
Future<void> tapAt(
  Offset at,
  Future<void> Function() frame,
  SendPointer send,
) async {
  final pointer = ++_pointer;
  send(
    PointerDownEvent(
      pointer: pointer,
      position: at,
      kind: PointerDeviceKind.mouse,
    ),
  );
  await frame();
  send(
    PointerUpEvent(
      pointer: pointer,
      position: at,
      kind: PointerDeviceKind.mouse,
    ),
  );
}

/// Clicks the text [text] in the review's list, or anywhere in the window
/// when [inList] says not, as History's All changes stands in the code's
/// place; false when it shows none.
Future<bool> tapInList(
  String text,
  Future<void> Function() frame, {
  required SendPointer send,
  bool inList = true,
}) async {
  bool listed(Element element) {
    var listed = false;
    element.visitAncestorElements((ancestor) {
      listed = ancestor.widget is ReviewList;
      return !listed;
    });
    return listed;
  }

  return _tapFirst(
    allLaidOut(
      (widget) => widget is RichText && widget.text.toPlainText() == text,
    ).where((element) => !inList || listed(element)),
    frame,
    send,
  );
}

/// Clicks [key] over the review's list, an icon by its name (design page 155);
/// false when it has none.
Future<bool> tapKey(
  ReviewKey key,
  Future<void> Function() frame, {
  required SendPointer send,
}) => _tapFirst(
  allLaidOut((widget) => widget is TabFaced && widget.name == key.label),
  frame,
  send,
);

Future<bool> _tapFirst(
  Iterable<Element> found,
  Future<void> Function() frame,
  SendPointer send,
) async {
  if (found.isEmpty) return false;
  await tapAt(rectOf(found.first).center, frame, send);
  return true;
}

/// Opens the team's review in [container] given the window, its list on
/// Commits and its code on All changes, after A225's row is clicked when
/// [pick] says; each step's word in the notes it gives back, and last
/// whether the code shows All changes then, which Commits shows first
/// where there's no All changes to click.
Future<List<String>> openMeasuredReview(
  ProviderContainer container, {
  required bool pick,
  required Future<void> Function(int count) frames,
  required SendPointer send,
}) async {
  Future<void> frame() => frames(1);
  await frames(120);
  container.read(openChatIdProvider.notifier).open(TeamReview.chat.id);
  await frames(60);
  final panel = container.read(sidePanelProvider.notifier);
  panel.openReview(TeamReview.id);
  await frames(60);
  panel.expand();
  await frames(90);
  final notes = <String>[];
  if (pick) {
    notes.add('units: ${await tapKey(ReviewKey.units, frame, send: send)}');
    await frames(60);
    notes.add('picked: ${await tapInList(measuredRow, frame, send: send)}');
    await frames(90);
  }
  notes.add('commits: ${await tapKey(ReviewKey.commits, frame, send: send)}');
  await frames(60);
  notes.add(
    'all changes: ${await tapInList('All changes', frame, send: send, inList: false)}',
  );
  await frames(90);
  if (allLaidOut((widget) => widget is ReviewCode).isEmpty) {
    notes.add('no code');
  }
  final review = container.read(reviewScopedProvider(TeamReview.id)).value;
  final place = container.read(reviewPlaceProvider(TeamReview.id));
  notes.add(
    'shows all changes: ${review != null && shownOf(review, place, whole: true) is ReviewAllShows}',
  );
  return notes;
}

/// How far down the code's view stands scrolled, so that a report shows
/// its wheel turned it; null where no code shows.
double? codeScrolled() {
  double? found;
  void visit(Element element) {
    if (found != null) return;
    if (element case StatefulElement(
      :final ScrollableState state,
    ) when state.widget.axisDirection == AxisDirection.down) {
      found = state.position.pixels;
      return;
    }
    element.visitChildren(visit);
  }

  for (final code in allLaidOut((widget) => widget is ReviewCode)) {
    code.visitChildren(visit);
  }
  return found;
}

/// Where the code's middle stands, which the wheel turns over.
Offset codeMiddle() {
  final code = allLaidOut((widget) => widget is ReviewCode);
  return code.isEmpty ? Offset.zero : rectOf(code.first).center;
}

/// A notch of the wheel over [at], down by [by], sent by [send].
void turnWheel(Offset at, SendPointer send, {double by = 90}) => send(
  PointerScrollEvent(
    position: at,
    scrollDelta: Offset(0, by),
    kind: PointerDeviceKind.mouse,
  ),
);

/// The scroll A273 timed: 160 notches down All changes, one each other
/// frame, the next file's lines coming each eight notches.
Future<void> scrollWhileLinesCome(
  Held held, {
  required Future<void> Function(int count) frames,
  required SendPointer send,
}) async {
  final at = codeMiddle();
  for (var notch = 0; notch < 160; notch++) {
    turnWheel(at, send);
    if (notch % 8 == 7) held.release();
    await frames(2);
  }
  await frames(60);
}

/// Each line row the window shows, by its change, its kind and its lines
/// at both ends, with where its top stands.
Map<String, double> rowsShown(Size window) => {
  for (final element in allLaidOut((widget) => widget is ReviewLineRow))
    if (rectOf(element) case final rect
        when rect.bottom > 0 && rect.top < window.height)
      if (element.widget case ReviewLineRow(:final row))
        '${row.change?.id}|${row.line.kind.name}|${row.line.oldLine}|'
                '${row.line.newLine}':
            rect.top,
};

/// What the code did as each file's lines came while it stood still, a
/// few notches in: in how many of the files' comings rows with their text
/// already showed, how many of those rows moved, the most any moved, and
/// in how many the first of them stood where it was.
Future<Map<String, Object>> holdStillWhileLinesCome(
  Held held,
  int files, {
  required Size window,
  required Future<void> Function(int count) frames,
  required SendPointer send,
}) async {
  final at = codeMiddle();
  for (var notch = 0; notch < 12; notch++) {
    turnWheel(at, send);
    await frames(2);
  }
  await frames(30);
  var moved = 0;
  var most = 0.0;
  var still = 0;
  var showing = 0;
  for (var file = 0; file < files; file++) {
    final before = rowsShown(window);
    if (before.isNotEmpty) showing++;
    held.release();
    await frames(30);
    final after = rowsShown(window);
    final top = before.entries.isEmpty
        ? null
        : (before.entries.toList()..sort((a, b) => a.value.compareTo(b.value)))
              .first;
    if (top != null && after[top.key] == top.value) still++;
    for (final MapEntry(:key, :value) in before.entries) {
      final now = after[key];
      if (now == null || (now - value).abs() < 0.5) continue;
      moved++;
      if ((now - value).abs() > most) most = (now - value).abs();
    }
  }
  return {
    'files': files,
    'withRowsShowing': showing,
    'rowsMoved': moved,
    'mostMovedPx': double.parse(most.toStringAsFixed(1)),
    'firstRowStill': still,
  };
}
