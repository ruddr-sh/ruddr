import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';

import '../../chats/support/pause_world.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/unsure_answers.dart';
import 'pull_world.dart' show claudeScreen;

/// Has each Claude that [world]'s hc starts from now on come up as one does
/// whose hc stood still while it started, as S763's probe saw it: its session
/// in, by its hook's label, its box on its screen, and no status, unless the
/// test tells one. A resumed one is on the session it resumes, a new one on
/// one named after its terminal, its transcript in [folder] (mechanics only).
void comesUpMute(PauseWorld world, {required String folder}) {
  world.terminals.onRun = (terminal) {
    world.terminals.screens[terminal] = claudeScreen('');
    final argv = (world.terminals.records[terminal]!['argv'] as List)
        .cast<String>();
    final session = switch (argv.indexOf('--resume')) {
      -1 => 's763-$terminal',
      final at => argv[at + 1],
    };
    world.reportSession(
      terminal,
      sessionId: session,
      path: '$folder/$session.jsonl',
    );
  };
}

/// Whether a call starts an agent.
bool starting(String method, Map<String, Object?> params) =>
    method == 'terminal.run';

/// Whether a call reads a terminal's screen.
bool reading(String method, Map<String, Object?> params) =>
    method == 'terminal.read';

/// Has hc refuse the next words typed into an agent of [world]'s, as it does
/// while that agent starts, nothing of them typed (mechanics only).
void nextRefused(PauseWorld world) {
  final answer = world.core.onCall;
  var refused = false;
  world.core.onCall = (method, params) {
    if (refused || !typing(method, params)) return answer(method, params);
    refused = true;
    throw FakeHcError('unavailable', 'still starting; nothing was typed');
  };
}

/// Has hc hold its answer to [method] on [terminal], as it takes its time
/// over it: until `goes`, once it was `asked` (mechanics only).
({Future<void> asked, void Function() goes}) holds(
  PauseWorld world,
  String method,
  String terminal,
) {
  final asked = Completer<void>();
  final goes = Completer<void>();
  final answer = world.core.onCall;
  world.core.onCall = (call, params) async {
    if (call == method && params['terminal'] == terminal) {
      if (!asked.isCompleted) asked.complete();
      await goes.future;
    }
    return answer(call, params);
  };
  return (asked: asked.future, goes: goes.complete);
}

/// Has hc answer [world]'s next start that it can't tell of it, and run it
/// only once the test `runs` it (mechanics only).
Future<void> Function() runsLate(PauseWorld world) {
  final asked = Completer<Map<String, Object?>>();
  final answer = world.core.onCall;
  world.core.onCall = (method, params) {
    if (asked.isCompleted || !starting(method, params)) {
      return answer(method, params);
    }
    asked.complete(params);
    throw unsure();
  };
  return () async {
    await Future.value(answer('terminal.run', await asked.future));
  };
}

/// Runs [launch], whose answer hc loses: the app hears of its agent once hc
/// tells of it, or that the answer was lost, its chat kept (mechanics only).
Future<void> answerLost(Future<void> Function() launch) async {
  try {
    await launch();
  } on AgentException catch (error) {
    // Its chat stays (SPEC §12.3): the scenario goes on in it.
    if (error.kind != AgentErrorKind.unavailable) rethrow;
  }
}

/// The chat [world] made last (mechanics only).
int newestChatOf(PauseWorld world) =>
    world.agents.chats.keys.reduce((a, b) => a > b ? a : b);
