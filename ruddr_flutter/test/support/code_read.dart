import 'dart:async' show Completer;

import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerScrollEvent;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart' show FilesFile;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show CodeLine;

import 'app.dart' show deliver;
import 'decision_read.dart' show paragraphs;
import 'files_fixtures.dart';
import 'motion.dart';
import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';
import 'reviews.dart';
import 'work_fixtures.dart' show CodeWork;

// The code you read as what stands around it changes, on the desktop and on
// the phone: a review's file of moorings, long enough to read in its middle,
// with your notes on its lines, two changes to review and a commit that
// writes lines over them.

/// The file's path, and how many moorings it has.
const mooringsPath = 'lib/moorings.dart';
const mooringsCount = 200;

/// Mooring [n]'s line.
String mooring(int n) => '  mooring($n);';

/// The [n]th line the change [of] takes out: twelve ropes over mooring 41,
/// and twelve chains over mooring 141.
String rope(int n) => '  rope($n);';
String chain(int n) => '  chain($n);';

/// The [n]th line a commit writes.
String swell(int n) => '  swell($n);';

/// The changes that take out the ropes, over moorings 1 to 90, and the
/// chains, over the rest.
const ropesOut = 'm1';
const chainsOut = 'm2';

/// Your note [id] on mooring [n].
PageEntry noteOn(int n, {required String id}) => PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 13, 50),
  id: id,
  note: id,
  words: 'Is mooring $n still in use?',
  path: '$mooringsPath:$n',
  text: mooring(n),
  address: ReviewPage.second,
);

/// What of a commit's file is here as the server sends it in stages: none of
/// it, its text or its changes' [lines] alone, whichever comes first, or
/// both.
enum CommitStage {
  coming(lines: false, text: false),
  textAlone(lines: false, text: true),
  linesAlone(lines: true, text: false),
  whole(lines: true, text: true);

  const CommitStage({required this.lines, required this.text});

  final bool lines;
  final bool text;
}

/// The moorings' lines, [swells] more written over mooring [over].
List<String> _linesWith(int swells, {int over = 1}) => [
  for (var n = 1; n <= mooringsCount; n++) ...[
    if (n == over)
      for (var each = 1; each <= swells; each++) swell(each),
    mooring(n),
  ],
];

/// The review of the moorings, the changes [marked] reviewed, your notes
/// [on] their moorings; once a commit wrote [swells] lines over mooring
/// [over], where it says so, its changes' lines and its text both here but as
/// [stage] says; PR #212's where it's [ofPull], whose notes hold drafts for
/// GitHub.
Review mooringsReview({
  bool ofPull = false,
  Set<String> marked = const {},
  Map<String, int> on = const {},
  int swells = 0,
  int over = 1,
  CommitStage stage = CommitStage.whole,
}) {
  final text = _linesWith(swells, over: over);
  final coming = !stage.lines;
  final committed = swells > 0;
  final last = committed ? ReviewPage.third : ReviewPage.second;
  // Each of its lines at the head, and those taken out over it.
  ReviewChange change(String id, {required int from, required int to}) {
    final lines = <ReviewLine>[];
    var old = from == 1 ? 0 : from - 1 + 12;
    var fresh = text.indexOf(mooring(from));
    if (from == 1) fresh = 0;
    final first = fresh;
    for (; fresh <= text.indexOf(mooring(to)); fresh++) {
      final words = text[fresh];
      if (words == mooring(41) || words == mooring(141)) {
        for (var each = 1; each <= 12; each++) {
          lines.add(
            ReviewLine(
              kind: ReviewLineKind.removed,
              oldLine: ++old,
              text: words == mooring(41) ? rope(each) : chain(each),
            ),
          );
        }
      }
      final came = words.startsWith('  swell');
      lines.add(
        ReviewLine(
          kind: came ? ReviewLineKind.added : ReviewLineKind.context,
          oldLine: came ? null : ++old,
          newLine: fresh + 1,
          text: words,
          commit: came ? ReviewPage.third : null,
        ),
      );
    }
    final olds = lines.where((line) => line.oldLine != null);
    return ReviewChange(
      id: id,
      oldStart: olds.first.oldLine!,
      oldCount: olds.length,
      newStart: first + 1,
      newCount: fresh - first,
      commits: const [ReviewPage.second],
      lines: coming ? const [] : lines,
    );
  }

  final changes = [
    change(ropesOut, from: 1, to: 90),
    change(chainsOut, from: 91, to: mooringsCount),
  ];
  final blob = 'moorings at $last over $over';
  final files = [
    ReviewFile(
      path: mooringsPath,
      newBlob: blob,
      changes: const [],
    ).withChanges(changes, linesIn: !coming),
  ];
  ReviewRow row(String key) => reviewRowOf(
    key,
    const [ropesOut, chainsOut],
    marked: marked,
    generated: const {},
  );
  final state = ReviewState(
    head: last,
    seenHead: ReviewPage.second,
    marked: marked,
    files: [row(mooringsPath)],
    commits: [row(ReviewPage.second)],
    places: {
      for (final MapEntry(key: id, value: n) in on.entries)
        id: (
          path: '$mooringsPath:${text.indexOf(mooring(n)) + 1}',
          side: CodeSide.head,
        ),
    },
  );
  final review = ReviewPage.reviewOf(files: files);
  final now = Review(
    page: review.page,
    source: ofPull ? ReviewSource.pr : review.source,
    url: ofPull ? PullReview.url : null,
    title: ofPull ? PullReview.title : null,
    github: ofPull ? PullReview.githubOf(threads: const []) : null,
    branch: review.branch,
    baseBranch: review.baseBranch,
    base: review.base,
    head: last,
    files: files,
    commits: review.commits,
    state: state,
  );
  return stage.text ? now.withTexts({blob: text.join('\n')}) : now;
}

/// The moorings among kestrel's files, or [worktree]'s, [swells] lines
/// written over their first, or cut to their first [count].
FilesFile mooringsFile({
  int swells = 0,
  int? count,
  String worktree = CodeFiles.kestrel,
}) => CodeFiles.dart(
  mooringsPath,
  [
    for (final line in _linesWith(swells).take(count ?? mooringsCount + swells))
      '$line\n',
  ].join(),
  worktree: worktree,
);

/// Has an agent write [swells] lines over the moorings' first line on disk,
/// the file's next read held until what it gives back is completed.
Completer<void> mooringsWritten(FakeBackend backend, {required int swells}) {
  final read = Completer<void>();
  backend
    ..filesHeld[(CodeFiles.kestrel, mooringsPath)] = read.future
    ..tellFile(mooringsFile(swells: swells));
  return read;
}

/// The app's world with the moorings among kestrel's files, whose language
/// finds mooring defined on line 1 from where line [from] calls it.
FakeBackend mooringsOnDisk({required int from}) => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [...CodeFiles.files, mooringsFile()],
  definitions: {
    (worktree: CodeFiles.kestrel, path: mooringsPath, line: from, start: 2): [
      (
        path: mooringsPath,
        side: CodeSide.head,
        line: 1,
        start: 2,
        length: 7,
        text: mooring(1),
      ),
    ],
  },
);

/// The app's world with the review of the moorings, a PR's where it's
/// [ofPull], and your notes [on] them, the changes [marked] reviewed, its
/// file here as [stage] says.
FakeBackend mooringsBackend({
  bool ofPull = false,
  Map<String, int> on = const {},
  Set<String> marked = const {},
  CommitStage stage = CommitStage.whole,
}) => ReviewPage.backend(
  review: mooringsReview(ofPull: ofPull, on: on, marked: marked, stage: stage),
  view: ReviewPage.viewOf([
    for (final MapEntry(key: id, value: n) in on.entries) noteOn(n, id: id),
  ]),
);

/// Opens the moorings in the review, given the window, in a window [tall].
Future<void> openMoorings(
  WidgetTester tester,
  FakeBackend backend, {
  double tall = 640,
}) async {
  await startWithReview(tester, backend, size: Size(1280, tall));
  await openReviewOnFile(tester, 'moorings.dart');
  await settle(tester);
}

/// Scrolls the code [code] finds until the row [at] finds starts [under]
/// the view's top.
Future<void> _scrollTo(
  WidgetTester tester,
  Finder code,
  int? Function() at, {
  required double under,
}) async {
  // Again once what came into the view is measured.
  for (var pass = 0; pass < 3; pass++) {
    final layout = codeLayoutIn(tester, code);
    codeScrollIn(tester, code).jumpTo(layout.scrollFor(at()!, under));
    await settle(tester);
  }
}

/// Scrolls the code [code] finds until its line reading [text] stands
/// [under] its view's top.
Future<void> readLineAt(
  WidgetTester tester,
  Finder code,
  String text, {
  required double under,
}) => _scrollTo(tester, code, () => _lineIn(tester, code, text), under: under);

int _lineIn(WidgetTester tester, Finder code, String text) => codeLayoutIn(
  tester,
  code,
).rows.indexWhere((row) => row is CodeLine && row.line.text == text);

/// Takes the code [code] finds to its line reading [text] at once, as a drag
/// of its scroll bar does, to where that line stands [under] its view's top as
/// far as its rows are known by then.
Future<void> jumpToLine(
  WidgetTester tester,
  Finder code,
  String text, {
  required double under,
}) async {
  final to = codeLayoutIn(
    tester,
    code,
  ).scrollFor(_lineIn(tester, code, text), under);
  codeScrollIn(tester, code).jumpTo(to);
  await settle(tester);
}

/// How many lines the text that the code [code] finds shows has.
int linesShownIn(WidgetTester tester, Finder code) =>
    codeLayoutIn(tester, code).rows.whereType<CodeLine>().length;

/// Where the view of the code [code] finds stands in the window.
Rect codeViewIn(WidgetTester tester, Finder code) {
  final view =
      codeScrollIn(tester, code).context.storageContext.findRenderObject()!
          as RenderBox;
  // Both its corners, as the phone's app is drawn at a scale of its own.
  return Rect.fromPoints(
    view.localToGlobal(Offset.zero),
    view.localToGlobal(view.size.bottomRight(Offset.zero)),
  );
}

/// Scrolls the code [code] finds as far down as it goes, and how far short of
/// that it stands.
Future<void> toFoot(WidgetTester tester, Finder code) async {
  // Again once what came into the view is measured.
  for (var pass = 0; pass < 3; pass++) {
    final position = codeScrollIn(tester, code);
    position.jumpTo(position.maxScrollExtent);
    await settle(tester);
  }
}

double shortOfFoot(WidgetTester tester, Finder code) {
  final position = codeScrollIn(tester, code);
  return position.maxScrollExtent - position.pixels;
}

/// Scrolls the review's code until the foot of your note [note]'s thread
/// stands [under] its view's top: its last [under] px in sight, or, below
/// 0, as far over the view.
Future<void> readUnderThread(
  WidgetTester tester,
  String note, {
  required double under,
}) => _scrollTo(
  tester,
  reviewCode,
  () => codeLayoutIn(tester, reviewCode).indexOf(('thread', note))! + 1,
  under: under,
);

/// Scrolls the code [code] finds until only the last [left] px of [what],
/// open in it, are in sight at its view's top.
Future<void> scrollPast(
  WidgetTester tester,
  Finder code,
  Finder what, {
  required double left,
}) async {
  final position = codeScrollIn(tester, code);
  final view = position.context.storageContext.findRenderObject()! as RenderBox;
  final foot = view.globalToLocal(tester.getBottomLeft(what)).dy;
  position.jumpTo(position.pixels + foot - left);
  await settle(tester);
}

/// Scrolls what [what] is in until it stands in the middle of its view, clear
/// of what's kept over either end of it, as a thread's head under the code's
/// lines.
Future<void> bringToMiddle(WidgetTester tester, Finder what) async {
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await settle(tester);
}

/// Turns the wheel over the code [code] finds until it went [by] px down,
/// and lets it settle.
Future<void> wheelBy(WidgetTester tester, Finder code, double by) async {
  tester.binding.handlePointerEvent(
    PointerScrollEvent(
      position: tester.getCenter(code),
      scrollDelta: Offset(0, by),
    ),
  );
  await settle(tester);
}

/// Rests a mouse on [what], or at [at] in the window, which stands still
/// under it.
Future<TestGesture> restMouse(WidgetTester tester, Finder what) =>
    restMouseAt(tester, tester.getCenter(what));
Future<TestGesture> restMouseAt(WidgetTester tester, Offset at) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(at);
  await settle(tester);
  return mouse;
}

/// Its agent answers your note [note] in [long] paragraphs.
Future<void> agentReplies(
  WidgetTester tester,
  FakeBackend backend,
  String note, {
  required int long,
}) async {
  backend.replyInPageNote(ReviewPage.id, note, paragraphs('Reply', long));
  await deliver(tester);
}

/// Its agent drafts your comment for GitHub in your note [note], in [long]
/// paragraphs.
Future<void> agentDrafts(
  WidgetTester tester,
  FakeBackend backend,
  String note, {
  required int long,
}) async {
  backend.draftInPageNote(ReviewPage.id, note, paragraphs('Draft', long));
  await deliver(tester);
}

/// You resolve your note [note] on your other device.
Future<void> youResolveElsewhere(
  WidgetTester tester,
  FakeBackend backend,
  String note,
) async {
  await backend.resolvePageNote(ReviewPage.id, note);
  await deliver(tester);
}

/// The review comes in as [review], marked on your other device or with a
/// commit more.
Future<void> reviewComes(
  WidgetTester tester,
  FakeBackend backend,
  Review review,
) async {
  backend.tellReview(review);
  await deliver(tester);
}

/// Where [what]'s top stands in the window.
double topOf(WidgetTester tester, Finder what) => tester.getTopLeft(what).dy;

/// A third down the view of [code], where a go to a line takes it.
Matcher aThirdDown(WidgetTester tester, Finder code) {
  final view = codeViewIn(tester, code);
  return moreOrLessEquals(view.top + view.height / 3, epsilon: 1);
}
