import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/checks_progress.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/checks_ring.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/run_squares.dart';

import 'descendant.dart';
import 'painted_ring.dart';
import 'pages.dart' show pagesTime;
import 'pull_checks.dart';
import 'reviews.dart';

// PR #212's checks by job, as its review lists them (A814; github.md, *The Checks
// list says how far they are, then each job*; design page 163), every word of them
// made up, and what a test reads of their squares and of how far they are.

/// A run named [name] that ended as [state], [took] minutes after it began,
/// [ago] minutes ago.
ReviewChecksRow ranFor(
  int took,
  String name, {
  required int number,
  ReviewChecksState state = ReviewChecksState.passed,
  int ago = 14,
  String? step,
}) => ReviewChecksRow(
  id: 'run/$number',
  name: name,
  state: state,
  startedAt: pagesTime.subtract(Duration(minutes: ago)),
  endedAt: pagesTime.subtract(Duration(minutes: ago - took)),
  url: 'https://github.com/acme/rocket-sled/actions/runs/9/job/$number',
  step: step,
);

/// A run named [name] that has gone for [minutes].
ReviewChecksRow goesFor(int minutes, String name, {required int number}) =>
    ReviewChecksRow(
      id: 'run/$number',
      name: name,
      state: ReviewChecksState.running,
      startedAt: pagesTime.subtract(Duration(minutes: minutes)),
      url: 'https://github.com/acme/rocket-sled/actions/runs/9/job/$number',
      waits: false,
    );

/// A run named [name] that waits for a machine.
ReviewChecksRow waitsFor(String name, {required int number}) => ReviewChecksRow(
  id: 'run/$number',
  name: name,
  state: ReviewChecksState.running,
  url: 'https://github.com/acme/rocket-sled/actions/runs/9/job/$number',
  waits: true,
);

ReviewChecksRow skippedRun(String name, {required int number}) =>
    ReviewChecksRow(
      id: 'run/$number',
      name: name,
      state: ReviewChecksState.skipped,
      startedAt: pagesTime,
      endedAt: pagesTime,
    );

/// The 506 checks design page 163 draws, by their jobs, in the order GitHub made
/// them.
abstract final class ManyChecks {
  static const systems = ['macos-latest', 'ubuntu-latest', 'windows-latest'];

  static final _names = <String>[
    for (final sdk in const ['3.47.3', '3.50.0'])
      for (final system in systems)
        for (var part = 1; part <= 12; part++)
          if (!(sdk == '3.50.0' && system == 'windows-latest' && part > 8))
            'Bootstrap tests ($sdk, $system, $part)',
    for (var part = 1; part <= 4; part++)
      for (final system in systems)
        'Integration tests (embedded PG, tide_server tagged ($part/4), $system)',
    for (var station = 1; station <= 26; station++)
      for (final system in systems)
        'Integration tests (station $station, $system)',
    for (var part = 1; part <= 148; part++) 'Unit tests ($part of 148)',
    for (var part = 1; part <= 64; part++) 'Migration tests ($part of 64)',
    for (var part = 1; part <= 48; part++) 'CLI end to end ($part of 48)',
    for (var part = 1; part <= 36; part++) 'Templates ($part of 36)',
    for (var part = 1; part <= 24; part++) 'Release build ($part of 24)',
    for (var part = 1; part <= 15; part++) 'Analyze ($part of 15)',
    for (var part = 1; part <= 6; part++) 'Docs ($part of 6)',
    for (var part = 1; part <= 6; part++) 'Publish dry run ($part of 6)',
    'Format',
  ];

  /// The five bootstrap tests that go, and for how many minutes; and the four
  /// integration tests.
  static const going = {
    'Bootstrap tests (3.47.3, ubuntu-latest, 8)': 6,
    'Bootstrap tests (3.47.3, windows-latest, 1)': 6,
    'Bootstrap tests (3.47.3, windows-latest, 8)': 5,
    'Bootstrap tests (3.50.0, windows-latest, 1)': 5,
    'Bootstrap tests (3.50.0, windows-latest, 4)': 4,
    'Integration tests (embedded PG, tide_server tagged (1/4), macos-latest)':
        8,
    'Integration tests (embedded PG, tide_server tagged (2/4), macos-latest)':
        8,
    'Integration tests (embedded PG, tide_server tagged (3/4), macos-latest)':
        7,
    'Integration tests (embedded PG, tide_server tagged (4/4), macos-latest)':
        7,
  };
  static const failedName =
      'Integration tests (embedded PG, tide_server tagged (2/4), ubuntu-latest)';
  static const failedStep = 'Run integration tests against embedded PG';

  /// How many minutes the [index]th of them took.
  static int _tookOf(String name, int index) => switch (name.split(' ').first) {
    'Bootstrap' => 6 + index % 3,
    'Integration' => 10 + index % 3,
    'Unit' => 3 + index % 2,
    _ => 2 + index % 4,
  };

  static ReviewChecks _of(
    ReviewChecksRow Function(int index, String name) rowOf,
  ) => MadeChecks.of([
    for (final (index, name) in _names.indexed) rowOf(index, name),
  ]);

  static ReviewChecksRow _ended(int index, String name, {required int ago}) =>
      name == 'Format'
      ? ReviewChecksRow(
          id: 'run/$index',
          name: name,
          state: ReviewChecksState.passed,
          startedAt: pagesTime.subtract(Duration(minutes: ago)),
          endedAt: pagesTime.subtract(
            Duration(minutes: ago) - const Duration(seconds: 21),
          ),
        )
      : name.startsWith('Publish dry run') && !name.contains('(1 ')
      ? skippedRun(name, number: index)
      : ranFor(_tookOf(name, index), name, number: index, ago: ago);

  /// 497 of them ended, nine still going, for 14 min so far.
  static final still = _of(
    (index, name) => switch (going[name]) {
      final minutes? => goesFor(minutes, name, number: index),
      null => _ended(index, name, ago: 14),
    },
  );

  /// The same, with one of the integration tests failed.
  static final failed = _of(
    (index, name) => name == failedName
        ? ranFor(
            10,
            name,
            number: index,
            state: ReviewChecksState.failed,
            step: failedStep,
          )
        : switch (going[name]) {
            final minutes? => goesFor(minutes, name, number: index),
            null => _ended(index, name, ago: 14),
          },
  );

  /// All of them ended well, in 18 min, five skipped.
  static final ended = _of(
    (index, name) => index == 0
        ? ranFor(8, name, number: index, ago: 18)
        : name == going.keys.last
        ? ranFor(12, name, number: index, ago: 12)
        : _ended(index, name, ago: 16),
  );

  /// 2 min after they began: 20 of the unit tests and two of the migrations' done, a
  /// few of each of four jobs going and the rest waiting for a machine.
  static final begun = _of((index, name) {
    int partOf(String job) => name.startsWith('$job (')
        ? int.tryParse(name.substring(job.length + 2).split(' ').first) ?? 0
        : 0;
    if (partOf('Unit tests') case final part when part > 0 && part <= 28) {
      return part <= 20
          ? ranFor(1, name, number: index, ago: 2)
          : goesFor(1, name, number: index);
    }
    return index < 6 || name.contains('tagged (1/4)')
        ? goesFor(1, name, number: index)
        : waitsFor(name, number: index);
  });
}

/// Fourteen checks, as page 163's *With 14 checks* has them: one alone that goes, a
/// job of three and ten more alone.
final fewChecks = MadeChecks.of([
  goesFor(4, 'Preview', number: 1),
  goesFor(9, 'Integration tests (windows-latest)', number: 2),
  goesFor(9, 'Integration tests (macos-latest)', number: 3),
  ranFor(9, 'Integration tests (ubuntu-latest)', number: 4, ago: 10),
  for (final (index, name) in const [
    'Format',
    'Analyze',
    'Unit tests',
    'Migrations',
    'Docs',
    'Web build',
    'Android build',
    'Licences',
    'Changelog',
    'Links in the docs',
  ].indexed)
    ranFor(1 + index % 5, name, number: 5 + index, ago: 10),
]);

/// The squares of [job] in the list.
Finder squaresOf(String job) => inChecks(
  find.byWidgetPredicate((widget) => widget is RunSquares && widget.job == job),
);

/// Each square of [job] as it's painted, in the order they stand, from the top left:
/// `passed`, `running`, `waiting`, `failed`, `cancelled` or `skipped`, or `turning`
/// for one between two of them; and where each stands in the window.
List<({String looks, Rect at})> paintedSquares(
  WidgetTester tester,
  String job,
) {
  final paint = descendant(
    of: squaresOf(job),
    matching: find.byType(CustomPaint),
  );
  final box = tester.renderObject<RenderBox>(paint);
  final canvas = TestRecordingCanvas();
  tester.widget<CustomPaint>(paint).painter!.paint(canvas, box.size);
  final palette = Palette.of(tester.element(paint));
  final parts = <({Offset at, Rect rect, String ink, bool line})>[];
  for (final call in canvas.invocations) {
    final (Rect rect, Paint drawn) = switch (call.invocation) {
      Invocation(
        memberName: #drawRRect,
        positionalArguments: [final RRect square, final Paint drawn],
      ) =>
        (square.outerRect, drawn),
      Invocation(
        memberName: #drawCircle,
        positionalArguments: [
          final Offset center,
          final double radius,
          final Paint drawn,
        ],
      ) =>
        (Rect.fromCircle(center: center, radius: radius), drawn),
      _ => throw TestFailure('A square of ${call.invocation.memberName}'),
    };
    final ink = drawn.color.toARGB32();
    parts.add((
      at: rect.center,
      rect: rect,
      line: drawn.style == PaintingStyle.stroke,
      ink: switch (ink) {
        _ when ink == palette.negative.toARGB32() => 'red',
        _ when ink == palette.line2.toARGB32() => 'faint',
        _ when ink == palette.ink2.toARGB32() => 'ink',
        _ when ink == palette.ink3.toARGB32() => 'dim',
        _ when ink == palette.ink.toARGB32() => 'mark',
        _
            when ink ==
                Color.lerp(palette.page, palette.positive, .58)!.toARGB32() =>
          'green',
        _ => '',
      },
    ));
  }
  final squares = <Offset, List<({Rect rect, String ink, bool line})>>{};
  for (final (:at, :rect, :ink, :line) in parts) {
    if (ink == 'mark') continue;
    (squares[at] ??= []).add((rect: rect, ink: ink, line: line));
  }
  return [
    for (final MapEntry(key: _, value: drawn) in squares.entries)
      (
        looks: switch (drawn) {
          [(rect: _, ink: 'green', line: false)] => 'passed',
          [(rect: _, ink: 'ink', line: true)] => 'running',
          [(rect: _, ink: 'faint', line: false)] => 'waiting',
          [(rect: _, ink: 'red', line: false)] => 'failed',
          [(rect: _, ink: 'red', line: true)] => 'cancelled',
          [(rect: _, ink: 'dim', line: false)] => 'skipped',
          _ => 'turning',
        },
        at: MatrixUtils.transformRect(
          box.getTransformTo(null),
          drawn.first.rect,
        ),
      ),
  ];
}

/// What [paintedSquares] of [job] look like, in their order.
List<String> squaresRead(WidgetTester tester, String job) => [
  for (final square in paintedSquares(tester, job)) square.looks,
];

/// Where in the window the [index]th square of [job] stands.
Offset squareAt(WidgetTester tester, String job, int index) =>
    paintedSquares(tester, job)[index].at.center;

/// What stands over the list of the checks, how far they are: its ring as it's
/// painted, what's in it, ✓, ✕ or how much is done, then its lines.
({PaintedRing? ring, String inIt, List<String> says}) progressRead(
  WidgetTester tester,
) {
  final head = inReviewList(find.byType(ChecksProgress));
  final ring = descendant(of: head, matching: find.byType(ChecksRing));
  String wordsOf(Element text) => (text.widget as RichText).text.toPlainText();
  final inRing = descendant(of: ring, matching: find.byType(RichText));
  final glyph = descendant(of: ring, matching: find.byType(Glyph));
  final within = inRing.evaluate().toSet();
  return (
    ring: paintedRing(tester, ring),
    inIt: [
      for (final text in within) wordsOf(text),
      for (final mark in glyph.evaluate())
        switch ((mark.widget as Glyph).data) {
          Glyphs.check => '✓',
          Glyphs.close => '✕',
          _ => '?',
        },
    ].join(),
    says: [
      for (final text in descendant(
        of: head,
        matching: find.byType(RichText),
      ).evaluate())
        if (!within.contains(text)) wordsOf(text),
    ],
  );
}
