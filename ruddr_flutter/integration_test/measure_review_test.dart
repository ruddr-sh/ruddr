// The review measure's counts in flutter_tester (A297; A273's ruling 7): a
// tool run when asked, never part of the app's suite or a land's check. On
// the scenario of `review_measure.dart`, it counts what the code builds in
// each frame as it scrolls while the files' lines come, and, held still a
// few notches down, how many rows already showing move as each file's lines
// come and whether the first row showing stays where it was. Frame times
// come from `measure_review.dart`'s profile build on Windows; flutter_tester
// draws on the CPU and in its own time, so it counts and never times. Its
// window is that build's, so that it opens the same review, All changes
// standing in History's place.
//
// Run it from ruddr_flutter, in flutter_tester, which `-d flutter-tester`
// names: `flutter test -d flutter-tester
// integration_test/measure_review_test.dart
// --dart-define=FIXTURE=<a225.json> --dart-define=MEASURE_OUT=<report>`,
// with `--dart-define=PICK=true` to pick A225's row first. Without it,
// `flutter test` runs an integration test on the Linux device, whose
// window WSLg shows on the owner's desktop (S517): never run it there.
@Tags(['hand'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart'
    show WebPageWeb, pageWebProvider;

import 'review_measure.dart';

const _fixturePath = String.fromEnvironment('FIXTURE');
const _out = String.fromEnvironment('MEASURE_OUT');
const _pick = bool.fromEnvironment('PICK');

/// The window the profile build on Windows lays out in, its runner's
/// 2560 by 1040 less its frame (`measure_review_windows.sh`).
const _window = Size(2544, 1001);

/// What each test reports, by its name, written to [_out] once all ran.
final _report = <String, Object>{'pick': _pick};

/// Starts the app on the measured review, its setup's notes reported as
/// [run]'s, and gives back what holds its files' lines, with the frames the
/// test draws by and how its clicks and wheel reach the app.
Future<(Held, Future<void> Function(int), SendPointer)> _start(
  WidgetTester tester,
  String run,
) async {
  tester.view
    ..physicalSize = _window
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // flutter_tester's live binding, which runs what's under integration_test,
  // lays the app out 800 by 600 whatever its view's size, unless told its
  // surface's: there the review stands docked, with no All changes. It
  // drops a device's pointer events too, so the test sends its own.
  await tester.binding.setSurfaceSize(_window);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  void send(PointerEvent event) => tester.binding.handlePointerEventForSource(
    event,
    source: TestBindingEventSource.test,
  );
  final fixture = readFixture(_fixturePath);
  final backend = measuredBackend(fixture);
  final held = Held(backend, filesIn(fixture));
  final container = ProviderContainer(
    overrides: [
      backendProvider.overrideWithValue(backend),
      pageWebProvider.overrideWithValue(WebPageWeb(backend, windows: false)),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    ExcludeFocus(
      child: UncontrolledProviderScope(
        container: container,
        child: const RuddrApp(),
      ),
    ),
  );
  // A frame, after what runs off the test's clock, as a file's colours
  // read on a thread of their own, has had its turn.
  Future<void> frames(int count) async {
    for (var n = 0; n < count; n++) {
      await tester.runAsync(() => Future<void>(() {}));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  _report['$run notes'] = await openMeasuredReview(
    container,
    pick: _pick,
    frames: frames,
    send: send,
  );
  return (held, frames, send);
}

void main() {
  tearDownAll(() {
    if (_out.isNotEmpty) File(_out).writeAsStringSync(jsonEncode(_report));
  });

  testWidgets('the scroll as the lines come, built frame by frame', (
    tester,
  ) async {
    final (held, frames, send) = await _start(tester, 'scroll');
    final built = <int>[];
    var now = 0;
    debugOnRebuildDirtyWidget = (_, _) => now++;
    try {
      Future<void> counted(int count) async {
        for (var n = 0; n < count; n++) {
          now = 0;
          await frames(1);
          built.add(now);
        }
      }

      await scrollWhileLinesCome(held, frames: counted, send: send);
    } finally {
      debugOnRebuildDirtyWidget = null;
    }
    held.releaseAll();
    await frames(30);
    final sorted = [...built]..sort();
    _report['scroll'] = {
      'frames': built.length,
      'builtInAll': built.fold<int>(0, (sum, each) => sum + each),
      'meanBuilt': double.parse(
        (built.fold<int>(0, (sum, each) => sum + each) / built.length)
            .toStringAsFixed(1),
      ),
      'p90Built': sorted[((sorted.length - 1) * .9).round()],
      'mostBuilt': sorted.last,
      'scrolledPx': ?codeScrolled()?.round(),
    };
  });

  testWidgets('held still as each file comes', (tester) async {
    final (held, frames, send) = await _start(tester, 'still');
    final view = tester.view;
    final still = await holdStillWhileLinesCome(
      held,
      filesIn(readFixture(_fixturePath)),
      window: view.physicalSize / view.devicePixelRatio,
      frames: frames,
      send: send,
    );
    _report['still'] = {...still, 'scrolledPx': ?codeScrolled()?.round()};
  });
}
