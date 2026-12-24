import 'dart:async';
import 'dart:io';

import '../agents/taught_skills.dart';
import '../decisions/owed_lines.dart';
import '../server_clock.dart';
import '../transcripts/launch_reads.dart' show SkillsHeld;

/// A running Claude told that a skill of Ruddr's changed since it loaded it
/// (S289; SPEC §8.6: a change that needs a skill reaches the agents already
/// running). Claude keeps a skill's text as it loaded it, and puts that
/// same copy back after each compaction; a relaunch resumes it with that
/// copy too: only loading the skill again gives it the new text, which its
/// compactions then put back.
///
/// At a chat's idle moment, as Relaunches looks at it ([look]), each skill
/// its session holds, as its transcript tells (TranscriptService
/// .skillsHeld), that is Ruddr's, and whose file's body hashes otherwise
/// now (TaughtSkills.bodyOf), owes it one line (TaughtSkills.changedLine),
/// typed in as a line of the `<ruddr-watch>` message, as your notes are
/// ([OwedLines]). A skill is Ruddr's when its folder is a plugin's in the
/// hooks' folder, by its real path: one loaded through the former
/// service's folder, a link to the hooks' folder since the rename (SPEC
/// §16), is Ruddr's too, and the same skill as through the hooks' own:
/// the newest copy the session came to hold through either is the one it
/// holds.
///
/// Once for each copy a session holds, each time a line puts it in its
/// context: a look after its line was owed owes none until the session
/// holds another copy, or a compaction puts the old one back, which leaves
/// out the line that told it (L348); and neither does a server started
/// after it, once the session's transcript holds the line after the copy,
/// as it does once the session took it. A session that never loaded the
/// skill, or loaded the text it has now, is owed none.
final class SkillLines implements OwedLines {
  SkillLines({
    required this.hooksDirectory,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// The hooks' folder, whose plugins' skills are Ruddr's.
  final String hooksDirectory;

  /// The skills chat `chatId`'s session holds, and the lines that told it
  /// they changed (TranscriptService.skillsHeld): set once the transcripts
  /// are; without it, no chat is looked at.
  Future<SkillsHeld> Function(int chatId)? held;

  /// The name chat `chatId`'s agent loads the skill in `folder` by, as
  /// its program reads the skill's plugin (TranscriptService.skillNameOf):
  /// set once the transcripts are; without it, no skill is named, and no
  /// line owed.
  Future<String?> Function(int chatId, String folder)? nameOf;

  final DateTime Function() _now;
  final void Function(String message) _log;

  final _owed = StreamController<int>.broadcast();

  /// The lines owed and not given yet, by their ids, each with its chat.
  final _lines = <int, ({int chatId, OwedLine line})>{};

  /// The copies a line was owed for since the server started: each one's
  /// chat, real folder, hash and the place of the line that put it in its
  /// session's context.
  final _told = <String>{};
  var _ids = 0;

  /// Owes chat [chatId] a line for each of Ruddr's skills its session
  /// holds whose file's text is another now, once for each copy held. The
  /// files are read before what it holds is taken (S392): a turn it ran
  /// while they were read is in what the look compares with them, so a
  /// copy a compaction replaced meanwhile owes no line, and the copy it
  /// put back owes the one line, never both. A read that fails is logged,
  /// and owes nothing.
  Future<void> look(int chatId) async {
    final read = held;
    if (read == null) return;
    final began = await _heldIn(read, chatId);
    if (began == null || began.held.isEmpty) return;
    final hooks = await _realPath(hooksDirectory);
    if (hooks == null) return;
    // The real folder of each of Ruddr's skills it came to hold, by the
    // folder it loaded it through, as the former service's and the hooks'
    // own are one; and each one's file as it is now.
    final reals = <String, String>{};
    for (final folder in began.held.keys) {
      final real = await _realPath(folder);
      if (real != null && real.startsWith('$hooks/')) reals[folder] = real;
    }
    final files = <String, ({String name, String hash})>{};
    for (final real in reals.values.toSet()) {
      if (await _skillAt(chatId, real) case final skill?) files[real] = skill;
    }
    if (files.isEmpty) return;
    final skills = await _heldIn(read, chatId);
    if (skills == null) return;
    // The copy it holds now of each, by the skill's real folder: the
    // newest it came to hold, through whichever folder it loaded it. One
    // it came to hold only after the files were read waits for its next
    // look.
    final copies = <String, ({String hash, int at})>{};
    for (final MapEntry(key: folder, value: copy) in skills.held.entries) {
      final real = reals[folder];
      if (real == null) continue;
      if ((copies[real]?.at ?? -1) < copy.at) copies[real] = copy;
    }
    var owes = false;
    for (final MapEntry(key: folder, value: (:hash, :at)) in copies.entries) {
      final now = files[folder];
      if (now == null || now.hash == hash) continue;
      // Told since this copy was last put in its context, as its
      // transcript has it: by a server before this one too.
      if ((skills.told[now.name] ?? -1) > at) continue;
      if (!_told.add([chatId, folder, hash, at].join('\n'))) continue;
      final id = ++_ids;
      _lines[id] = (
        chatId: chatId,
        line: (
          id: id,
          at: _now().toUtc(),
          line: TaughtSkills.changedLine(now.name),
        ),
      );
      owes = true;
    }
    if (owes && !_owed.isClosed) _owed.add(chatId);
  }

  /// The skills chat [chatId]'s session holds, as [read] tells them now;
  /// null for a read that fails, which is logged.
  Future<SkillsHeld?> _heldIn(
    Future<SkillsHeld> Function(int chatId) read,
    int chatId,
  ) async {
    try {
      return await read(chatId);
    } on Object catch (error) {
      _log('chat $chatId\'s skills weren\'t read: $error');
      return null;
    }
  }

  /// [path] with its links followed; null for one that isn't there.
  static Future<String?> _realPath(String path) async {
    try {
      return await Directory(path).resolveSymbolicLinks();
    } on FileSystemException {
      return null;
    }
  }

  /// The skill in [folder] as its files are now: its name as chat
  /// [chatId]'s agent's Skill tool takes it ([nameOf]), and the hash of
  /// its body; null for one whose files can't be read or name it none,
  /// which is logged.
  Future<({String name, String hash})?> _skillAt(
    int chatId,
    String folder,
  ) async {
    final named = nameOf;
    if (named == null) return null;
    try {
      final text = await File('$folder/SKILL.md').readAsString();
      if (await named(chatId, folder) case final name?) {
        return (
          name: name,
          hash: TaughtSkills.hashOf(TaughtSkills.bodyOf(text)),
        );
      }
      _log('the skill at $folder has a plugin with no name');
    } on Object catch (error) {
      _log('the skill at $folder wasn\'t read: $error');
    }
    return null;
  }

  @override
  Stream<int> get owed => _owed.stream;

  @override
  bool owes(int chatId) => _lines.values.any((it) => it.chatId == chatId);

  @override
  List<OwedLine> owedTo(int chatId) => [
    for (final it in _lines.values)
      if (it.chatId == chatId) it.line,
  ];

  @override
  Future<void> given(Iterable<int> ids) async {
    for (final id in ids) {
      _lines.remove(id);
    }
  }

  /// Ends [owed].
  Future<void> close() => _owed.close();
}
