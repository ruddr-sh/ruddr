import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/news.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart'
    show attentionsProvider;

import '../support/fixtures.dart';

// What one chat brings costs by that chat, however many you have (A661): no
// other chat's dot is read again for it, nor its Allow?s and its stops, and a
// chat that didn't change keeps what the window made of it.

/// A chat at rest that counts, with [onRead], each time what its dot and its
/// thread's Allow?s are made of is read.
class ReadChat extends Chat {
  const ReadChat({
    required super.id,
    required super.name,
    required super.project,
    required super.projectId,
    required super.palette,
    required super.folder,
    required super.latest,
    required super.latestAt,
    required super.seed,
    required this.onRead,
  });

  final void Function() onRead;

  @override
  List<Approval> get approvals {
    onRead();
    return super.approvals;
  }

  @override
  List<Member> get members {
    onRead();
    return super.members;
  }
}

/// harbor's chat number [n] at rest, told by [onRead] when given.
Chat berth(int n, {void Function()? onRead, String? line}) => ReadChat(
  id: ChatId(1000 + n),
  name: 'Berth $n',
  project: MadeUp.harbor.name,
  projectId: MadeUp.harbor.id,
  palette: MadeUp.harbor.palette,
  folder: MadeUp.harbor.folder,
  latest: line ?? 'Berth $n is taken.',
  latestAt: DateTime(2026, 11, 6, 14, line == null ? 20 : 40),
  seed: 'ab34',
  onRead: onRead ?? () {},
);

/// A window none of whose chats is open, every row's dot and every thread's
/// Allow?s read in it.
class Window {
  Window(List<Chat> chats) : _chats = chats {
    addTearDown(_lists.close);
    addTearDown(_reads.dispose);
    _reads.listen(attentionsProvider, (_, _) {});
    for (final chat in chats) {
      _reads.listen(chatNewsProvider(chat.id), (_, _) {});
    }
  }

  List<Chat> _chats;
  final _lists = StreamController<List<Chat>>();
  late final _reads = ProviderContainer(
    overrides: [
      backendProvider.overrideWithValue(FakeBackend(chats: const [])),
      shownChatProvider.overrideWithValue(null),
      chatsProvider.overrideWith((ref) => _lists.stream),
    ],
  );

  /// The server lists its chats.
  Future<void> listed() {
    _lists.add(_chats);
    return pumpEventQueue();
  }

  /// The server tells [chat]'s new row, every other as it was.
  Future<void> told(Chat chat) {
    _chats = [for (final each in _chats) each.id == chat.id ? chat : each];
    return listed();
  }

  /// The chats whose teams have an agent stopped, by their marks.
  Set<ChatId> get stopped => _reads.read(rowCallsProvider).stopped;

  /// What [chat]'s thread asks you to allow.
  List<String> allowsIn(ChatId chat) => [
    for (final piece in _reads.read(attentionsProvider)[chat] ?? const [])
      if (piece case Asked(:final approval)) approval.summary,
  ];
}

/// Build's chat, which coordinates reviewer.
final build = Chat(
  id: const ChatId(1101),
  name: 'Build',
  project: MadeUp.harbor.name,
  projectId: MadeUp.harbor.id,
  members: const [Member(chat: ChatId(1102), name: 'reviewer')],
  latest: 'reviewer reads it now.',
  latestAt: DateTime(2026, 11, 6, 14, 20),
  seed: 'ab34',
);

/// Its reviewer at rest, or [stopped] at an error its coordinator sent on to
/// you.
Chat reviewer({bool stopped = false}) => Chat(
  id: const ChatId(1102),
  name: 'reviewer',
  memberName: 'reviewer',
  coordinator: build.id,
  project: MadeUp.harbor.name,
  projectId: MadeUp.harbor.id,
  state: stopped ? AgentState.stopped : AgentState.idle,
  stop: stopped ? AgentStop.error : null,
  stopForward: stopped ? 'It stops at each try.' : null,
  latest: 'Read.',
  latestAt: DateTime(2026, 11, 6, 14, 20),
  seed: 'ab56',
);

void main() {
  group('Given a window with 40 chats at rest, and one with 160,', () {
    var reads = 0;
    late Window few;
    late Window many;

    setUp(() async {
      few = Window([
        for (var n = 1; n <= 40; n++) berth(n, onRead: () => reads++),
      ]);
      many = Window([
        for (var n = 1; n <= 160; n++) berth(n, onRead: () => reads++),
      ]);
      await few.listed();
      await many.listed();
    });

    test("when Berth 2's agent writes a line in each, "
        'then no other chat of either is read again for it.', () async {
      // Each was read as its window listed it.
      final asListed = reads;
      reads = 0;

      await few.told(berth(2, line: 'Berth 2 is free.'));
      await many.told(berth(2, line: 'Berth 2 is free.'));

      expect(
        (readAsListed: asListed >= 200, readAgain: reads),
        (readAsListed: true, readAgain: 0),
      );
    });
  });

  test('Given Build and its reviewer at rest, beside Docs pass, '
      "when the reviewer's agent stops, and Build sends it on to you, "
      'then the marks of both say an agent stopped.', () async {
    final window = Window([build, reviewer(), MadeUp.docsPass]);
    await window.listed();

    await window.told(reviewer(stopped: true));

    expect(window.stopped, {build.id, reviewer().id});
  });

  test(
    "Given Map tiles' agent waiting on your Allow? of git push origin tiles, and Docs pass at rest, "
    "when Docs pass' agent writes a line, "
    "then Map tiles' thread still holds its Allow?.",
    () async {
      final window = Window(MadeUp.chats);
      await window.listed();

      await window.told(
        MadeUp.docsPass.copyWith(
          latest: 'The docs are in.',
          latestAt: DateTime(2026, 11, 6, 14, 40),
        ),
      );

      expect(window.allowsIn(MadeUp.mapTiles.id), ['git push origin tiles']);
    },
  );
}
