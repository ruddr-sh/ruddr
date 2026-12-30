import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;

import 'fixtures.dart';
import 'pause_steps_fixtures.dart';

// What the server refuses of what you press on the PC (A685), for the desktop
// and the phone: the refusal, and the servers that give it.

/// Why the server refuses, as a PC whose disk is full does.
const diskFull = Refused("Your PC's disk is full.");

/// A server that stops each agent at its step, on [chats], and refuses what
/// you press ([diskFull]).
FakeBackend refusingSteps(List<Chat> chats, Clock clock) =>
    PauseStepsPage.backend(chats, clock)..pressRefusal = diskFull;

/// The same of a server that can also compact first, whose Pause all asks.
FakeBackend refusingAsks(List<Chat> chats, Clock clock) =>
    PauseStepsPage.compacting(chats, clock)..pressRefusal = diskFull;

/// Design pages held at Claude's capacity, its next try at 14:36, and Search
/// on Claude Code 2.1.300 with 2.1.330 installed, on a server that refuses
/// what you press ([diskFull]).
FakeBackend refusingInterrupted() =>
    FakeBackend(
        chats: [
          for (final chat in ChatState.atRest)
            if (chat.id == ChatState.search.id)
              chat.copyWith(
                agentVersion: const AgentVersion(
                  runs: '2.1.300',
                  newer: '2.1.330',
                ),
              )
            else
              chat,
        ],
        projects: Projects.all,
      )
      ..endsShort(
        ChatState.designPages.id,
        Interruption(
          cause: InterruptionCause.capacity,
          since: DateTime(2026, 11, 6, 14, 30),
          nextTryAt: DateTime(2026, 11, 6, 14, 36),
        ),
      )
      ..pressRefusal = diskFull;

/// Search held by Claude's usage limit until 16:00, every other agent at rest,
/// on a server that refuses what you press ([diskFull]).
FakeBackend refusingHeld() => FakeBackend(
  chats: [
    for (final chat in ChatState.atRest)
      if (chat.id == ChatState.search.id)
        chat.copyWith(
          state: AgentState.idle,
          word: 'error',
          interruption: Interruption(
            cause: InterruptionCause.usageLimit,
            since: DateTime(2026, 11, 6, 14, 20),
            nextTryAt: DateTime(2026, 11, 6, 16, 5),
            window: UsageWindowKind.fiveHours,
            waitsFor: LimitWait.itsReset,
            waitsOn: 'Second',
          ),
        )
      else
        chat,
  ],
  projects: Projects.all,
)..pressRefusal = diskFull;
