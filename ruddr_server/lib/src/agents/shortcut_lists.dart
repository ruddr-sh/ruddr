import 'dart:async';
import 'dart:io';

import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import 'agent_programs.dart';
import 'left_out.dart';
import 'shortcut_part.dart';

/// A kept answer ([ShortcutLists]): its lists, when it came, the number of
/// the ask that gave it, and the sessions it's been asked for.
typedef _Kept = ({
  AgentLists lists,
  DateTime at,
  int number,
  Set<String?> sessions,
});

/// What a box lists for the agent that will read it (S230; shortcuts.md,
/// Each agent lists its own): each agent's skills and commands, asked of
/// the agent itself, headless, through its program's part
/// ([AgentProgram.shortcuts]), in the folder the box is for, with what the
/// chat's role leaves out off; never read from the agent's folders.
///
/// Each answer is kept by its agent, its folder and what its role leaves
/// out, so a list opens at once: asked when a box first names that agent
/// there, and again when a box of a session it wasn't asked for opens it,
/// as a chat's new one, the kept answer given first meanwhile. No talk
/// stays open after it answered: a skill added mid-session shows at the
/// next session (the coordinator's answer 4). A talk is the agent's
/// program run once for its answer, failed once [wait] has passed, then
/// told to end and stopped if it doesn't ([talkWith]), in the background:
/// its answer doesn't wait for its end.
final class ShortcutLists {
  /// Asks each agent through [programs], the command line of its CLI, as
  /// the machine runs it, before its part's flags; [versionOf] gives its
  /// installed version, for the commands its piece names by version.
  ShortcutLists({
    this.programs = const {},
    String? Function(AgentKind kind)? versionOf,
    this.wait = const Duration(seconds: 30),
    Directory? under,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _versionOf = versionOf ?? ((_) => null),
       under = under ?? Directory.systemTemp,
       _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  /// Each agent's CLI's command line, by its kind; none asks none.
  final Map<AgentKind, List<String>> programs;

  /// How long an agent may take to answer.
  final Duration wait;

  /// Where the lists' own folder is made, for what a talk writes of its
  /// own, as Cursor's copy of its config.
  final Directory under;

  final String? Function(AgentKind kind) _versionOf;
  final DateTime Function() _now;
  final void Function(String message) _log;

  /// Each kept answer, by [_keyOf]: its lists, when it came, the number of
  /// the ask that gave it, and the sessions it's been asked for.
  final _kept = <String, _Kept>{};

  /// Each ask under way, by [_keyOf] and the session it's for, with its
  /// number: a second box of that session shares it; one of another
  /// session asks anew, as its session's start may have brought a skill.
  final _asking = <String, ({int number, Future<AgentLists> lists})>{};

  /// How many asks began: the newest's answer is the one kept.
  var _asks = 0;

  /// Each talk under way, until its program ended.
  final _talks = <Future<void>>{};

  Future<Directory>? _folder;
  var _closed = false;

  /// [kind]'s lists in [folder], for a chat whose role leaves out
  /// [leftOut], in [session], null for a chat not started yet: the kept
  /// answer at once, when there is one; then, unless it was asked for
  /// [session], the agent's own answer, asked now.
  ///
  /// Throws [AgentException]: `unavailable` when nothing's kept and the
  /// agent can't be asked or doesn't answer.
  Stream<ChatShortcuts> watch(
    AgentKind kind,
    String folder,
    LeftOut leftOut, {
    String? session,
  }) async* {
    final program = programOf(kind);
    if (program == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no agent $kind',
      );
    }
    final part = program.shortcuts;
    if (part == null) {
      yield _shortcutsOf(program, null);
      return;
    }
    final key = _keyOf(kind, folder, leftOut);
    final kept = _kept[key];
    if (kept != null) yield _shortcutsOf(program, kept);
    if (kept != null && kept.sessions.contains(session)) return;
    final asking = '$key\n${session ?? '\u0000'}';
    final ({int number, Future<AgentLists> lists}) ask;
    final AgentLists lists;
    try {
      ask = _asking[asking] ??= (
        number: ++_asks,
        // Gone once it answered: the callback returns nothing for
        // whenComplete to wait on.
        lists: _ask(program, part, folder, leftOut).whenComplete(() {
          _asking.remove(asking);
        }),
      );
      lists = await ask.lists;
    } on AccountException catch (error) {
      _log('${program.name}\'s lists in $folder: ${error.message}');
      if (kept != null) return;
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: '${program.name} gave no lists: ${error.message}',
      );
    }
    // An older ask's answer, come after a newer one's, leaves the newer
    // one kept, and its session asked for all the same.
    final before = _kept[key];
    final answer = before != null && before.number > ask.number
        ? before
        : (
            lists: lists,
            at: _now().toUtc(),
            number: ask.number,
            sessions: const <String?>{},
          );
    final _Kept now = (
      lists: answer.lists,
      at: answer.at,
      number: answer.number,
      sessions: {...?before?.sessions, session},
    );
    _kept[key] = now;
    yield _shortcutsOf(program, now);
  }

  /// Ends the talks under way and removes the lists' folder; an ask after it
  /// fails.
  Future<void> close() async {
    _closed = true;
    await Future.wait([..._talks]);
    final made = _folder;
    _folder = null;
    if (made == null) return;
    try {
      final folder = await made;
      if (await folder.exists()) await folder.delete(recursive: true);
    } on FileSystemException catch (error) {
      _log('the lists\' folder: ${error.message}');
    }
  }

  /// What a kept answer is kept by: its agent, its folder and what its role
  /// leaves out.
  static String _keyOf(AgentKind kind, String folder, LeftOut leftOut) =>
      '${kind.name}\n$folder\n${leftOut.hash ?? ''}';

  /// [program]'s lists as a box takes them, from [kept], each without the
  /// commands its terminal keeps; none for an agent that can't list.
  ChatShortcuts _shortcutsOf(
    AgentProgram program,
    _Kept? kept,
  ) {
    final keeps = program.keptCommands(_versionOf(program.kind));
    return ChatShortcuts(
      agent: program.kind,
      skills: [
        for (final skill in kept?.lists.skills ?? const <AgentShortcut>[])
          if (!keeps.contains(skill.name)) skill,
      ],
      commands: [
        for (final command in kept?.lists.commands ?? const <AgentShortcut>[])
          if (!keeps.contains(command.name)) command,
      ],
      kept: keeps.toList()..sort(),
      card: [
        for (final name in program.cardCommands)
          if (keeps.contains(name)) name,
      ]..sort(),
      askedAt: kept?.at,
    );
  }

  /// Asks [program]'s agent through [part], in [folder], with [leftOut]
  /// off: its answer, once it answered; its talk ends meanwhile.
  ///
  /// Throws [AccountException] when it can't be asked, or doesn't answer.
  Future<AgentLists> _ask(
    AgentProgram program,
    ShortcutPart part,
    String folder,
    LeftOut leftOut,
  ) async {
    final command = programs[program.kind];
    if (command == null || _closed) {
      throw AccountException('there\'s no ${program.name} on this machine');
    }
    final Directory own;
    try {
      own = await (await (_folder ??= under.createTemp(
        'ruddr-lists.',
      ))).createTemp('${program.kind.name}.');
    } on FileSystemException catch (error) {
      throw AccountException('no folder for its talk: ${error.message}');
    }
    final answered = Completer<AgentLists>();
    final version = _versionOf(program.kind);
    Future<void> talk() async {
      try {
        await talkWith(
          [...command, ...part.flagsFor(leftOut)],
          program.name,
          (talk) async {
            final lists = await part.read(talk, version: version);
            if (!answered.isCompleted) answered.complete(lists);
          },
          folder: folder,
          wait: wait,
          environment: await part.environmentFor(leftOut, own.path),
          jsonRpc: part.jsonRpc,
          log: _log,
        );
      } on Object catch (error) {
        if (!answered.isCompleted) {
          answered.completeError(switch (error) {
            AccountException() => error,
            FileSystemException(:final message) => AccountException(message),
            _ => AccountException('$error'),
          });
        }
      } finally {
        try {
          await own.delete(recursive: true);
        } on FileSystemException {
          // Gone with the lists' folder.
        }
      }
    }

    final ended = talk();
    _talks.add(ended);
    unawaited(ended.whenComplete(() => _talks.remove(ended)));
    return answered.future;
  }
}
