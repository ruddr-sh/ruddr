import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../projects/folder_moves.dart' show replaceFile;
import '../server_clock.dart';

/// The entries Ruddr added to your Cursor's `hooks.json` while it ran
/// Cursor's agent (S187, L242), each by its event and its exact command.
/// Cursor went whole (S316; the owner, 2026-12-03: "Let's not carry any
/// legacy Cursor behavior"), so these come back out of the file at the
/// installed server's start, as they went in at a launch, and every other
/// entry stays.
const ruddrCursorEntries = {
  'beforeSubmitPrompt': "cat >/dev/null; echo '{\"continue\":true}'",
  'stop': "cat >/dev/null; echo '{}'",
};

/// Whether [entry] is one Ruddr added for [command]: the command alone, as
/// L242 wrote it. An entry of the same command with anything beside it,
/// as a timeout, is yours: L242 added none for an event that held one.
bool _ruddrs(Object? entry, String command) =>
    entry is Map && entry.length == 1 && entry['command'] == command;

/// Takes [ruddrCursorEntries] out of `hooks.json` in [cursorHome], each
/// event's other entries kept in their order, and an event left with none
/// gone; whether it changed the file. A file that holds none of them is
/// left as it is; so is one that isn't Cursor's hooks object, which throws
/// [FormatException]. The file it changes is kept beside it as
/// `hooks.json.bak-<ms>`, as its install kept it, and the new one put in
/// its place whole, a link's target's place for a link ([replaceFile]).
Future<bool> removeRuddrCursorEntries({
  required String cursorHome,
  DateTime Function() now = serverNow,
}) async {
  final file = File('$cursorHome/hooks.json');
  if (!file.existsSync()) return false;
  final existing = await file.readAsString();
  if (existing.trim().isEmpty) return false;
  final decoded = jsonDecode(existing);
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('hooks.json is not a JSON object');
  }
  final hooks = decoded['hooks'];
  if (hooks == null) return false;
  if (hooks is! Map<String, Object?>) {
    throw const FormatException('"hooks" in hooks.json is not an object');
  }
  final updated = <String, Object?>{...hooks};
  var removed = false;
  for (final MapEntry(key: event, value: command)
      in ruddrCursorEntries.entries) {
    final entries = hooks[event];
    if (entries == null) continue;
    if (entries is! List<Object?>) {
      throw FormatException('"$event" in hooks.json is not a list');
    }
    if (!entries.any((entry) => _ruddrs(entry, command))) continue;
    final kept = [...entries.where((entry) => !_ruddrs(entry, command))];
    if (kept.isEmpty) {
      updated.remove(event);
    } else {
      updated[event] = kept;
    }
    removed = true;
  }
  if (!removed) return false;
  await File(
    '${file.path}.bak-${now().millisecondsSinceEpoch}',
  ).writeAsString(existing);
  await replaceFile(
    file,
    '${const JsonEncoder.withIndent('  ').convert({...decoded, 'hooks': updated})}\n',
  );
  return true;
}

/// The server's start's step that takes Ruddr's entries out of your
/// Cursor's `hooks.json` under [home], the user's
/// ([removeRuddrCursorEntries]), logging to [log] what it did or why it
/// left the file: an [installed] server's alone, which the next install
/// starts (S316). A development run, a checkout's, leaves your files as
/// they are. It never fails the start.
Future<void> retireRuddrCursorEntries({
  required bool installed,
  required String? home,
  required void Function(String line) log,
  DateTime Function() now = serverNow,
}) async {
  if (!installed || home == null) return;
  final file = '$home/.cursor/hooks.json';
  try {
    if (await removeRuddrCursorEntries(
      cursorHome: '$home/.cursor',
      now: now,
    )) {
      log('cursor: took Ruddr\'s entries out of $file');
    }
  } on FormatException catch (error) {
    log('cursor: left $file as it is: ${error.message}');
  } on FileSystemException catch (error) {
    log(
      'cursor: left Ruddr\'s entries in $file: ${error.message}, '
      '${error.path}',
    );
  } on AgentException catch (error) {
    log('cursor: left Ruddr\'s entries in $file: ${error.message}');
  }
}
