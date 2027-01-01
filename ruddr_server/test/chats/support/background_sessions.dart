import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/background_views.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import 'chat_world.dart';

// What the tests of what runs beside a chat's turns stand on (S976; mechanics
// only).

/// A [kind] agent in [world] whose session [sessionId] has its transcript at
/// [path], written before this terminal of its read it.
Future<AgentView> withSession(
  ChatWorld world,
  AgentKind kind,
  String path, {
  String sessionId = 'session',
}) async {
  // Before any of the probes' lines: the terminal that wrote them.
  world.terminals.createdAt = DateTime.utc(2026, 11);
  final agent = await world.launch(kind: kind);
  await world.labelSession(agent.id, sessionId: sessionId, path: path);
  return agent;
}

/// What an app sees of what runs beside [world]'s chats' turns, told as soon as
/// it moves; what they log goes to [log].
BackgroundViews viewsOf(ChatWorld world, {List<String>? log}) {
  final views = BackgroundViews(
    agents: world.agents,
    list: world.list,
    transcripts: world.transcripts,
    every: const Duration(milliseconds: 20),
    log: log?.add,
  );
  addTearDown(views.close);
  return views;
}

/// Sets the mode of the file at [path] to [mode], as `chmod` takes it.
Future<void> setMode(String path, String mode) async {
  final set = await Process.run('chmod', [mode, path]);
  if (set.exitCode != 0) throw StateError('chmod $mode $path: ${set.stderr}');
}

/// Lets nobody read [file] any more, then prints [text] on in it, as a command
/// that holds its file open does.
Future<void> printUnread(File file, String text) async {
  final held = await file.open(mode: FileMode.append);
  try {
    await setMode(file.path, '000');
    await held.writeString(text);
  } finally {
    await held.close();
  }
}

/// Waits until a view that logs to [log] tried to tell what it shows, and
/// couldn't read it.
Future<void> untilUnread(List<String> log) => until(
  () => log.any((line) => line.startsWith('could not tell what chat')),
  what: 'a read that fails',
);

/// What [stream] told so far, heard until the test ends.
final class Heard<T> {
  Heard(Stream<T> stream) {
    _heard = stream.listen(told.add, onError: errors.add);
    addTearDown(stop);
  }

  final told = <T>[];
  final errors = <Object>[];
  late final StreamSubscription<T> _heard;

  Future<void> stop() => _heard.cancel();

  /// Waits until the last it told is as [test] says.
  Future<T> untilTold(bool Function(T told) test, String what) async {
    await until(() => told.isNotEmpty && test(told.last), what: what);
    return told.last;
  }

  /// Waits until it told one as [test] says, whatever came after it, as a run's
  /// page does after what the run says of itself: the first of them.
  Future<T> untilAnyTold(bool Function(T told) test, String what) async {
    await until(() => told.any(test), what: what);
    return told.firstWhere(test);
  }
}
