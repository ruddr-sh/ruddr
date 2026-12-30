import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/handed_view.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/view_keeper.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';

import 'app.dart';
import 'captures.dart' show desktopDrawing;
import 'pages.dart';
import 'phone.dart' show setWindowSize;

/// The file a computer's window keeps its view in for the next start, in
/// memory, as it writes and reads it, so that a test starts the window
/// again on what the last one kept.
class FakeHandedView extends HandedView {
  FakeHandedView([List<String>? kept])
    : _kept = kept == null ? null : jsonEncode(kept),
      super(File('kept-in-memory'));

  String? _kept;

  /// How many times the window wrote it.
  var writes = 0;

  /// The arguments kept; null while none are.
  List<String>? get kept => switch (_kept) {
    final kept? => [...(jsonDecode(kept) as List).cast<String>()],
    null => null,
  };

  @override
  Future<List<String>?> read() async => kept;

  @override
  Future<void> write(List<String> args) async {
    writes++;
    _kept = jsonEncode(args);
  }
}

/// A server that lists nothing until it [comesUp], as one whose machine
/// just started.
class SlowServer extends FakeBackend {
  SlowServer({
    super.chats,
    super.projects,
    super.decisions,
    super.decisionViews,
  });

  final _answers = Completer<void>();

  /// It's up, and lists what it holds.
  void comesUp() => _answers.complete();

  Stream<T> _late<T>(Stream<T> Function() list) async* {
    await _answers.future;
    yield* list();
  }

  @override
  Stream<List<Chat>> watchChats() => _late(super.watchChats);

  @override
  Stream<List<Project>> watchProjects() => _late(super.watchProjects);

  @override
  Stream<List<Decision>> watchDecisions() => _late(super.watchDecisions);

  @override
  Stream<List<AgentPage>> watchAgentPages() => _late(super.watchAgentPages);
}

/// Starts Ruddr on a computer as `main` starts it with [args], on
/// [backend], in place of any window there was, its view kept in [kept],
/// its pages on [web], in a window of [frame], [size] large, with any other
/// [overrides], and lets what the server lists come and settle.
Future<void> startRuddr(
  WidgetTester tester,
  FakeBackend backend, {
  required FakeHandedView kept,
  List<String> args = const [],
  FakePageWeb? web,
  WindowFrame? frame,
  Size size = desktopDrawing,
  List<Override> overrides = const [],
}) async {
  setWindowSize(tester, size);
  await tester.pumpWidget(const SizedBox());
  final start = await HandedView.startOf(args, kept);
  await pumpApp(
    tester,
    backend: backend,
    frame: frame ?? FakeFrame(),
    clock: drawingClock(pagesTime),
    overrides: [
      pageWebProvider.overrideWithValue(web ?? FakePageWeb()),
      handedViewProvider.overrideWithValue(kept),
      ...startedWith(start),
      ...overrides,
    ],
  );
  await readDecisions(tester);
  await letPageSettle(tester);
}

/// Lets the window's view rest until it's kept.
Future<void> letItRest(WidgetTester tester) => tester.pump(ViewKeeper.rest);

/// Closes the window, as its ✕ does: the app is asked before it exits.
Future<void> closeRuddr(WidgetTester tester) async {
  await tester.binding.handleRequestAppExit();
  await tester.pumpWidget(const SizedBox());
}
