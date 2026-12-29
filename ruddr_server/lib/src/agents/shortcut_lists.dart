import 'dart:async';
import 'dart:io';

import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import '../refusals.dart';
import '../server_clock.dart';
import 'agent_programs.dart';
import 'feature_reads.dart';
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
/// Each answer is kept by its agent, its folder, what its role leaves out and
/// the version it runs, so a list opens at once: asked when a box first names
/// that agent there, and again when a box of a session it wasn't asked for
/// opens it, as a chat's new one, the kept answer given first meanwhile. No
/// talk stays open after it answered: a skill added mid-session shows at the
/// next session (the coordinator's answer 4). A talk is the agent's
/// program run once for its answer, failed once [wait] has passed, then
/// told to end and stopped if it doesn't ([talkWith]), in the background:
/// its answer doesn't wait for its end.
final class ShortcutLists {
  /// Asks each agent through [programs], the command line of its CLI, as
  /// the machine runs it, before its part's flags; [versionOf] gives its
  /// installed version, for the commands its piece names by version, and
  /// [features] which of what a role turns off it has (S631).
  ShortcutLists({
    this.programs = const {},
    String? Function(AgentKind kind)? versionOf,
    this.features,
    this.wait = const Duration(seconds: 30),
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _versionOf = versionOf ?? ((_) => null),
       _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// Each agent's CLI's command line, by its kind; none asks none.
  final Map<AgentKind, List<String>> programs;

  /// Which features each agent's program has, as its launch goes by; none
  /// has a talk turn off all its role names.
  final FeatureReads? features;

  /// How long an agent may take to answer.
  final Duration wait;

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

  var _closed = false;

  /// [kind]'s lists in [folder], for a chat whose role leaves out
  /// [leftOut], in [session], null for a chat not started yet: the kept
  /// answer at once, when there is one; then, unless it was asked for
  /// [session], the agent's own answer, asked now. It ends once they're
  /// told: a box's watch, which stays open, asks again as its chat starts
  /// a new session or takes another role ([AgentService.watchShortcuts]).
  ///
  /// Its commands are those of its CLI's [version], the one the chat's agent
  /// runs, which an install since leaves as it was (S775); the installed one's
  /// for null, as a new chat starts on it.
  ///
  /// Throws [AgentException]: `unavailable` when nothing's kept and the
  /// agent can't be asked or doesn't answer.
  Stream<ChatShortcuts> watch(
    AgentKind kind,
    String folder,
    LeftOut leftOut, {
    String? session,
    String? version,
  }) async* {
    version ??= _versionOf(kind);
    final program = programOf(kind);
    if (program == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no agent $kind',
      );
    }
    final part = program.shortcuts;
    if (part == null) {
      yield _shortcutsOf(program, null, version);
      return;
    }
    final key = _keyOf(kind, folder, leftOut, version);
    final kept = _kept[key];
    if (kept != null) yield _shortcutsOf(program, kept, version);
    if (kept != null && kept.sessions.contains(session)) return;
    final asking = '$key\n${session ?? '\u0000'}';
    final ({int number, Future<AgentLists> lists}) ask;
    final AgentLists lists;
    try {
      ask = _asking[asking] ??= (
        number: ++_asks,
        // Gone once it answered: the callback returns nothing for
        // whenComplete to wait on.
        lists: _ask(program, part, folder, leftOut, version).whenComplete(() {
          _asking.remove(asking);
        }),
      );
      lists = await ask.lists;
    } on AccountException catch (error) {
      _log('${program.name}\'s lists in $folder: ${error.message}');
      if (kept != null) return;
      throw refusal(
        AgentErrorKind.unavailable,
        '${program.name} gave no lists: ${error.message}',
        says: '${program.name} gave no list of its commands. Try again.',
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
    yield _shortcutsOf(program, now, version);
  }

  /// Ends the talks under way; an ask after it fails.
  Future<void> close() async {
    _closed = true;
    await Future.wait([..._talks]);
  }

  /// What a kept answer is kept by: its agent, its folder, what its role
  /// leaves out and its CLI's version.
  static String _keyOf(
    AgentKind kind,
    String folder,
    LeftOut leftOut,
    String? version,
  ) => '${kind.name}\n$folder\n${leftOut.hash ?? ''}\n${version ?? ''}';

  /// [program]'s lists as a box takes them, from [kept], each without the
  /// commands its terminal keeps on its CLI's [version]; none for an agent
  /// that can't list.
  static ChatShortcuts _shortcutsOf(
    AgentProgram program,
    _Kept? kept,
    String? version,
  ) {
    final keeps = program.keptCommands(version);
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
      keptAlone: program.keptAlone(version).toList()..sort(),
      card: [
        for (final name in program.cardCommands)
          if (keeps.contains(name)) name,
      ]..sort(),
      askedAt: kept?.at,
    );
  }

  /// Asks [program]'s agent through [part], in [folder], with [leftOut]
  /// off, its commands those of its CLI's [version]: its answer, once it answered; its talk ends meanwhile.
  ///
  /// Throws [AccountException] when it can't be asked, or doesn't answer.
  Future<AgentLists> _ask(
    AgentProgram program,
    ShortcutPart part,
    String folder,
    LeftOut leftOut,
    String? version,
  ) async {
    final command = programs[program.kind];
    if (command == null || _closed) {
      throw AccountException('${program.name} isn\'t on $yourPc');
    }
    final answered = Completer<AgentLists>();
    final known = await features?.known(program.kind, leftOut) ?? leftOut;
    final environment = part.environmentFor(known);
    Future<T> again<T>(
      List<String> flags,
      Future<T> Function(AccountTalk talk) body,
    ) => talkWith(
      [...command, ...flags],
      program.name,
      body,
      folder: folder,
      wait: wait,
      environment: environment,
      log: _log,
    );
    Future<void> talk() async {
      try {
        await again(part.flagsFor(known), (talk) async {
          final lists = await part.read(talk, version: version, again: again);
          if (!answered.isCompleted) answered.complete(lists);
        });
      } on Object catch (error) {
        if (!answered.isCompleted) {
          answered.completeError(switch (error) {
            AccountException() => error,
            FileSystemException(:final message) => AccountException(message),
            _ => AccountException('$error'),
          });
        }
      }
    }

    final ended = talk();
    _talks.add(ended);
    unawaited(ended.whenComplete(() => _talks.remove(ended)));
    return answered.future;
  }
}
