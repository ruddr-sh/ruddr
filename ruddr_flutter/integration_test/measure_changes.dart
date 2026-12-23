// A411's measure: a tool run when asked, never part of the app's suite or a
// land's check, as A181's is.
//
// How long the app takes to make each frame as the rest of a release, 500
// changes, opens and folds in What's new (changelog.md, *Releases*). It is
// the app itself on the fake backend, updated to a made-up 1.1.0, in the
// window it's given: one as small as a phone's has the phone's sheet.
//
// It opens no window and needs none shown: it makes the frames itself, one
// after another, a sixtieth of a second apart on the app's clock, and times
// each one's build, layout and paint. What the GPU then does isn't in it.
// The line is pressed from inside, never through the system's input.
//
// Build it in release or profile mode with
// `-t integration_test/measure_changes.dart`. It prints its report in lines
// that start `A411-MEASURE`: for each time the rest opens and folds, the
// slowest frames of the half second after, in ms, how many went over a
// sixtieth of a second, and over how many the sheet's height moved, none
// when the Mac or the PC has its animations off. Then it exits.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';

import '../test/support/fixtures.dart' show ChatState;

/// A sixtieth of a second, in which a frame must be made.
const _frame = Duration(microseconds: 16667);

/// The app's clock, which each frame moves on.
var _clock = Duration.zero;

void _say(String what) => stdout.writeln('A411-MEASURE $what');

/// What a release's build carries: 1.1.0, its line and its rest of 500
/// changes, over 1.0.0.
String _carried() => jsonEncode([
  for (final (version, rest) in [('1.1.0', 500), ('1.0.0', 0)]) ...[
    {
      'file': version,
      'type': 'feat',
      'text': 'Shows a map of every harbor, its tides beside it.',
      'version': version,
      'at': '2026-11-03T09:00:00.000',
      'release': 'line',
    },
    for (var n = 0; n < rest; n++)
      {
        'file': '$version-$n.md',
        'type': const ['fix', 'feat', 'perf'][n % 3],
        'text':
            'Keeps tide $n where you left it on `the map`, however far you '
            'scrolled since, and however many came in above it meanwhile.',
        'version': version,
        'at': '2026-10-20T09:00:00.000',
        'release': 'rest',
      },
  ],
]);

/// How many frames since [_moves] was set to none moved the sheet's height.
var _moves = 0;
var _height = 0.0;

void _readHeight() {
  final sheet = _elementOf<WhatsNewSheet>();
  final height = (sheet?.renderObject as RenderBox?)?.size.height ?? 0;
  if (height != _height) _moves++;
  _height = height;
}

/// Makes [count] frames, and how long each took, in ms.
Future<List<double>> _frames(int count) async {
  final binding = WidgetsBinding.instance;
  final took = <double>[];
  for (var n = 0; n < count; n++) {
    _clock += _frame;
    final watch = Stopwatch()..start();
    binding.handleBeginFrame(_clock);
    // What the frame's start brings runs before it's drawn, as the engine
    // has it.
    await Future<void>.microtask(() {});
    binding.handleDrawFrame();
    took.add(watch.elapsedMicroseconds / 1000);
    _readHeight();
    // What waits for the app between two frames.
    await Future<void>.delayed(Duration.zero);
  }
  return took;
}

String _slowest(List<double> took) {
  final by = [...took]..sort((a, b) => b.compareTo(a));
  final over = took.where((ms) => ms * 1000 > _frame.inMicroseconds).length;
  final moved = _moves;
  _moves = 0;
  return '${by.take(4).map((ms) => ms.toStringAsFixed(1)).join(', ')}; '
      '$over of ${took.length} over budget; the sheet moved over $moved';
}

/// The first widget of type [T] in the window; none when it shows none.
T? _first<T extends Widget>() => _elementOf<T>()?.widget as T?;

/// Its element.
Element? _elementOf<T extends Widget>() {
  Element? found;
  void visit(Element element) {
    if (found != null) return;
    element.widget is T ? found = element : element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(visit);
  return found;
}

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // The app draws no frame of its own: each is one of [_frames]'.
  binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  final kept = await Directory.systemTemp.createTemp('measure-changes');
  final builds = BuildsFile(File('${kept.path}/builds.json'));
  final carried = _carried();
  Future<KnownChanges> startAs(String build, String carries) =>
      KnownChanges.load(
        build: build,
        asset: () async => carries,
        kept: builds,
        now: DateTime.now(),
        platform: defaultTargetPlatform,
      );
  await startAs(
    'b100',
    jsonEncode([
      for (final entry in jsonDecode(carried) as List)
        if ((entry as Map)['version'] == '1.0.0') entry,
    ]),
  );
  final changes = await startAs('b110', carried);
  await kept.delete(recursive: true);
  runApp(
    ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(FakeBackend(chats: ChatState.atRest)),
        changesAtStartProvider.overrideWithValue(changes),
      ],
      child: const RuddrApp(),
    ),
  );
  await Future<void>.delayed(const Duration(milliseconds: 200));
  await _frames(120);

  final size =
      binding.platformDispatcher.implicitView!.physicalSize /
      binding.platformDispatcher.implicitView!.devicePixelRatio;
  _say(
    '${FormFactor.ofSize(size).name} ${size.width.round()} × '
    '${size.height.round()}, ${kProfileMode
        ? 'profile'
        : kReleaseMode
        ? 'release'
        : 'debug'}',
  );
  for (var round = 1; round <= 6; round++) {
    final line = _first<RestLine>();
    if (line == null) throw StateError("What's new shows no rest.");
    _moves = 0;
    line.onTap();
    final opened = await _frames(30);
    if (_first<RestLine>()?.open != true) throw StateError('It never opened.');
    _say('$round opens: ${_slowest(opened)}');
    _first<RestLine>()!.onTap();
    _say('$round folds: ${_slowest(await _frames(30))}');
  }
  exit(0);
}
