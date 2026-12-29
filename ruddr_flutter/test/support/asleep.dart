import 'dart:async';

import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';

import 'fixtures.dart';
import 'pause_steps_fixtures.dart';

/// A server whose resumes wait for the test to let a terminal join, the row
/// saying meanwhile that its agent starts.
class StartsLater extends FakeBackend {
  StartsLater({super.chats, super.threads, super.clock});

  @override
  Future<void> resume(ChatId chat) async {
    resumes.add(chat);
    starts(chat);
  }

  /// [chat]'s agent starts, as your message or its Resume starts it.
  void starts(ChatId chat) => chats = [
    for (final row in chats)
      row.id == chat ? row.copyWith(resuming: true) : row,
  ];

  /// [chat]'s terminal joins.
  Future<void> joins(ChatId chat) async {
    final asked = resumes.length;
    await super.resume(chat);
    resumes.length = asked;
  }
}

/// A server that stops each agent at its step, and takes Resume all without a
/// word of whom it brings back until the test has it say so ([names]).
class NamesLater extends FakeBackend {
  NamesLater(List<Chat> chats, Clock clock)
    : super(
        chats: chats,
        projects: Projects.all,
        clock: clock,
        machine: const Machine(vm: 'WSL', name: 'Desk'),
        pauseAllTold: PauseStepsPage.told,
      );

  final _named = Completer<List<ChatId>>();

  @override
  Future<List<ChatId>> resumeAll() {
    resumeAlls++;
    return _named.future;
  }

  /// Answers Resume all, and tells every app, that [back] come back.
  void names(List<ChatId> back) {
    _named.complete(back);
    pauseAllTold = pauseAllTold!.bringing(back);
  }
}

/// [chat] at rest with no process, as the server lists it once Pause all or a
/// restart let go of it with nothing under way (S783): no terminal, so that
/// hc has no word for it, though it had one, and its last words kept. As it
/// starts, it's [resuming] too, until its terminal joins.
Chat asleep(Chat chat, {bool resuming = false}) =>
    _withNoTerminal(chat).copyWith(asleep: true, resuming: resuming);

/// [chat] paused by itself at [at], as the server lists it: no terminal, and
/// when it paused.
Chat pausedAlone(Chat chat, {required DateTime at}) =>
    _withNoTerminal(chat).copyWith(pausedAt: at);

/// [chat] at work on a turn, in its terminal.
Chat atWork(Chat chat) => chat.copyWith(
  agentId: chat.agentId ?? 't${chat.id.value}',
  state: AgentState.working,
  word: 'working',
);

Chat _withNoTerminal(Chat chat) => Chat(
  id: chat.id,
  name: chat.name,
  project: chat.project,
  projectId: chat.projectId,
  palette: chat.palette,
  folder: chat.folder,
  kind: chat.kind,
  seed: chat.seed,
  latest: chat.latest ?? 'Its change is in.',
  latestAt: chat.latestAt,
  newsAt: chat.newsAt,
  coordinator: chat.coordinator,
  memberName: chat.memberName,
  members: chat.members,
  hadTerminal: true,
);

/// Search's team of five, each member by its name there: its coordinator, its
/// prototyper and its tester, and its implementer and its reviewer.
abstract final class TeamOfFive {
  static final prototyper = _member(21, 'prototyper');
  static final implementer = _member(22, 'implementer');
  static final reviewer = _member(23, 'reviewer');
  static final tester = _member(24, 'tester');

  /// Search, its coordinator, at rest in its terminal.
  static final search = TeamState.teamOf(ChatState.search, [
    prototyper,
    implementer,
    reviewer,
    tester,
  ]).copyWith(agentId: 't8', word: 'idle');

  /// All five held by Pause all since [at], as their rows are while it stands,
  /// at rest as it took them or not.
  static List<Chat> heldAt(DateTime at) => [
    for (final chat in [search, prototyper, implementer, reviewer, tester])
      pausedAlone(chat, at: at).copyWith(inPauseAll: true),
  ];

  /// A member at rest in its terminal.
  static Chat _member(int id, String name) => TeamState.member(
    id: id,
    name: name,
    of: ChatState.search,
    kind: AgentKind.claude,
    seed: 'five$id',
    agentId: 't$id',
    word: 'idle',
  );
}
