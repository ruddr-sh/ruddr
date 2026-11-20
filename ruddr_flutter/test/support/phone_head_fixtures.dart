import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import 'app.dart';
import 'fixtures.dart';

/// Design page 21's chat (`design/phone/index.html`, Two rows and A long
/// team): Conflict resolution v2, pebble_sync's coordinator, with a team
/// of three, or of seven, three pages, two threads, and one decision
/// waiting on you, its thread as the page draws it at 21:46.
abstract final class PhoneHead {
  /// A time on the evening the page draws.
  static DateTime at(int hour, int minute) =>
      DateTime(2026, 11, 14, hour, minute);

  /// When the page draws it, as its phone's clock says.
  static final drawnAt = at(21, 46);

  /// The coordinator, idle, alone.
  static final alone = Chat(
    id: const ChatId(41),
    name: 'Conflict resolution v2',
    project: Projects.pebbleSync.name,
    projectId: Projects.pebbleSync.id,
    palette: Projects.pebbleSync.palette,
    folder: Projects.pebbleSync.folder,
    latest: "Its review asked for one test more; the fix is on its way.",
    latestAt: at(21, 44),
    seed: 'a5y2',
    agentId: 't41',
    word: 'idle',
  );

  /// Its team's members, the first seven as the page's faces draw them,
  /// the first three its team, the seven its long one; then helpers, for
  /// teams longer than the page draws.
  static final members = [
    for (final (index, (name, seed)) in [
      ('implementer', 'aw3r'),
      ('reviewer', 'a3ux'),
      ('tester', '252m'),
      ('prober', 'aqx7'),
      ('designer', 'a9k1'),
      ('second reviewer', 'a4m8'),
      ('writer', 'a6t2'),
      for (var helper = 1; helper <= 13; helper++)
        ('helper $helper', 'ah${helper}x'),
    ].indexed)
      TeamState.member(
        id: 42 + index,
        name: name,
        title: 'Conflict resolution, $name',
        of: alone,
        kind: AgentKind.claude,
        seed: seed,
        agentId: 't${42 + index}',
        word: 'idle',
      ),
  ];

  /// The thread as the page draws it.
  static final thread = <ThreadItem>[
    YourMessage(
      id: 'back-off',
      at: at(21, 38),
      text: "Can the retry back off once the queue's empty?",
    ),
    AgentMessage(
      id: 'drains',
      at: at(21, 40),
      text:
          "Yes: the queue drains in batches of 500, and with nothing left it "
          'waits 30 s before it looks again. Batch uploads is in review.',
    ),
    AgentMessage(
      id: 'one-test-more',
      at: at(21, 44),
      text: "Its review asked for one test more; the fix is on its way.",
    ),
  ];

  /// Its three pages, each seen at its latest version, none waiting on you.
  static final pages = [
    for (final (index, topic) in const [
      'retry-backoff',
      'conflict-rules',
      'batch-uploads',
    ].indexed)
      AgentPage(
        id: PageId(41 + index),
        project: Projects.pebbleSync.id,
        topic: topic,
        chat: alone.id,
        file: 'docs/$topic.html',
        latestVersion: 1,
        seenVersion: 1,
        openedAt: at(20, 10 + index),
      ),
  ];

  /// Its two threads, each waiting on its agent with your reply.
  static final threads = [
    for (final (index, topic) in const [
      'Back off on an empty queue',
      'Keep the batch size',
    ].indexed)
      ChatThread(
        id: ChatThreadId(41 + index),
        chat: alone.id,
        number: index + 1,
        topic: topic,
        openedAt: at(21, 20 + index),
        replies: 2,
        lastAt: at(21, 30 + index),
        yoursIn: true,
      ),
  ];

  /// Keep retries past a restart?, waiting on you.
  static final restart = Decision(
    id: const DecisionId(41),
    project: Projects.pebbleSync.id,
    topic: 'retries',
    code: 'p1',
    chat: alone.id,
    state: DecisionState.waiting,
    kind: DecisionKind.one,
    latestVersion: 1,
    openedAt: at(21, 42),
    question: 'Keep retries past a restart?',
  );

  /// The coordinator with the first [size] of [members] as its team, its
  /// agent at its terminal as before.
  static Chat withTeam(int size) => alone.copyWith(
    members: [
      for (final member in members.take(size))
        Member(chat: member.id, name: member.memberName!),
    ],
  );

  /// The page's server: the chat with the first [team] of [members], and
  /// of its pages, threads and decision those [doors] lead to.
  static FakeBackend backend({
    required int team,
    required Set<PanelKind> doors,
  }) => FakeBackend(
    chats: [withTeam(team), ...members.take(team)],
    projects: Projects.all,
    threads: {alone.id: thread},
    pages: doors.contains(PanelKind.pages) ? pages : const [],
    chatThreads: {if (doors.contains(PanelKind.threads)) alone.id: threads},
    decisions: doors.contains(PanelKind.decisions) ? [restart] : const [],
    clock: drawingClock(drawnAt),
  );

  /// Every door the page draws.
  static const allDoors = {
    PanelKind.pages,
    PanelKind.decisions,
    PanelKind.threads,
  };

  /// Its row on Home.
  static const row = 'Conflict resolution v2 · pebble_sync';
}
