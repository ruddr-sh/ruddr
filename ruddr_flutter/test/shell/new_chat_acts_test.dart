import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind, Chat, ChatId;
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/new_chat.dart' show newChatProvider;
import 'package:ruddr_flutter/src/shell/open_chat.dart' show openChatIdProvider;

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/fixtures.dart';
import '../support/focus.dart' show rowReads;
import '../support/motion.dart';
import 'answer_lost_test.dart' show builds, holdNextAnswer, loseNextAnswer;
import 'new_chat_name_test.dart' show nameNewChat;

// A new chat's first message is an act of yours (A425; A425's answer 3):
// in the frame you send it, its row reads your message as its line and its
// thread holds it on its way, the server's start held a while; its chat
// takes its place as it starts, your message in it once, and a start the
// server refuses brings the draft back as it stood.

/// The first message the tests send.
const words = 'Next: the empty state for Search.';

/// How many times the chat area draws [words].
int shownInChatArea(String words) => find
    .descendant(
      of: find.byType(ChatArea),
      matching: find.text(words, findRichText: true),
    )
    .evaluate()
    .length;

/// Opens Search on [backend] in a desktop window, then a new chat from it,
/// with any other [overrides].
Future<void> openNewChat(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
}) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    seeds: () => 'as56',
    overrides: overrides,
  );
  await showChat(tester, ChatState.search.id);
  await tapPlus(tester);
  await settle(tester);
}

/// Writes [words] in the new chat's box, sends them, and draws the frame
/// after.
Future<void> sendFirst(WidgetTester tester) async {
  await writeInComposer(tester, words);
  await ctrlEnter(tester);
  await tester.pump();
}

void main() {
  group(
    'Given Search open on the desktop, and a new chat opened from it, the server holding its start,',
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ChatState.atRest));

      testWidgets('when its first message is sent, '
          'then in the frame you send it its thread holds the message.', (
        tester,
      ) async {
        holdLaunches(backend);
        await openNewChat(tester, backend);

        await sendFirst(tester);

        expect(shownInChatArea(words), 1);
      });

      testWidgets(
        'when its first message is sent, '
        'then in the frame you send it its row reads the message as its line.',
        (tester) async {
          holdLaunches(backend);
          await openNewChat(tester, backend);

          await sendFirst(tester);

          expect(rowReads(tester, 'New chat').line, words);
        },
      );

      testWidgets(
        'when its first message is sent and its agent starts, '
        'then its chat stands in the new chat\'s place, holding the message once.',
        (tester) async {
          final held = holdLaunches(backend);
          await openNewChat(tester, backend);
          await sendFirst(tester);

          held.complete();
          await deliver(tester);
          await settle(tester);

          final container = containerOf(tester);
          final started = backend.chats
              .singleWhere((chat) => chat.seed == 'as56')
              .id;
          expect(
            (
              newChat: container.read(newChatProvider) == null,
              open: container.read(openChatIdProvider) == started,
              words: shownInChatArea(words),
            ),
            (newChat: true, open: true, words: 1),
          );
        },
      );

      testWidgets(
        'when its first message is sent and the server refuses its start, '
        'then its card stands again, the message back in its box.',
        (tester) async {
          final held = holdLaunches(backend);
          backend.launchRefusal = 'no room for another agent';
          await openNewChat(tester, backend);
          await sendFirst(tester);

          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              cards: newChatCard.evaluate().length,
              box: tester.widget<EditableText>(composerField).controller.text,
            ),
            (cards: 1, box: words),
          );
        },
      );

      testWidgets('when its first message is sent and Search is opened, '
          'then its row stays, the message its line (A425).', (tester) async {
        holdLaunches(backend);
        await openNewChat(tester, backend);
        await sendFirst(tester);

        await showChat(tester, ChatState.search.id);
        await settle(tester);

        expect(rowReads(tester, 'New chat').line, words);
      });

      testWidgets(
        'when its first message is sent, the answer to its start lost on its way, and 10 s pass, '
        "then its row says On its way, the message its line, and nothing says it wasn't sent (A425's answer 2).",
        (tester) async {
          final held = holdLaunches(backend);
          await openNewChat(tester, backend);
          await sendFirst(tester);

          held.completeError(TimeoutException('the launch'));
          await deliver(tester);
          await tester.pump(Acts.wait);
          await settle(tester);

          final row = rowReads(tester, 'New chat');
          expect(
            (
              line: row.line,
              time: row.time,
              notSent: find.textContaining('Not sent').evaluate().length,
            ),
            (line: words, time: 'On its way', notSent: 0),
          );
        },
      );

      testWidgets(
        'when its first message is sent and the server answers nothing in 10 s, '
        "then its row says On its way in its time's place.",
        (tester) async {
          holdLaunches(backend);
          await openNewChat(tester, backend);
          await sendFirst(tester);

          await tester.pump(Acts.wait);
          await tester.pump();

          expect(rowReads(tester, 'New chat').time, 'On its way');
        },
      );

      testWidgets(
        "when its first message is sent, and another device's new chat with the same face, as56, is listed meanwhile, "
        'then the window stays on your new chat, and carries on into your own once the server starts it (A445).',
        (tester) async {
          final held = holdLaunches(backend);
          await openNewChat(tester, backend);
          await sendFirst(tester);
          backend.launchesAfter = null;
          final other = await backend.launch(
            kind: AgentKind.claude,
            folder: ChatState.search.folder!,
            task: 'Plan the release.',
            seed: 'as56',
            sendId: 'w2-1',
          );
          await deliver(tester);
          await settle(tester);
          final container = containerOf(tester);
          final openWithOther = container.read(openChatIdProvider);

          held.complete();
          await deliver(tester);
          await settle(tester);

          final yours = backend.chats
              .singleWhere((chat) => chat.seed == 'as56' && chat.id != other)
              .id;
          expect(
            [openWithOther == other, container.read(openChatIdProvider)],
            [false, yours],
          );
        },
      );

      testWidgets(
        'when its first message is sent, and the server lists its chat before its answer, '
        'then its chat stands in the new chat\'s place before that answer (A445).',
        (tester) async {
          final answer = holdNextAnswer(backend);
          await openNewChat(tester, backend);
          await sendFirst(tester);
          await deliver(tester);
          await settle(tester);
          final open = containerOf(tester).read(openChatIdProvider);
          answer.complete();
          await deliver(tester);

          expect(
            open,
            backend.chats.singleWhere((chat) => chat.seed == 'as56').id,
          );
        },
      );

      testWidgets(
        'when its first message is sent to a server before S629, its chats carrying no id, and the server lists its chat before its answer, '
        'then its chat stands in the new chat\'s place before that answer, found by its face (A445).',
        (tester) async {
          backend.sendIdsBack = false;
          final answer = holdNextAnswer(backend);
          await openNewChat(tester, backend);
          await sendFirst(tester);
          await deliver(tester);
          await settle(tester);
          final open = containerOf(tester).read(openChatIdProvider);
          answer.complete();
          await deliver(tester);

          expect(
            open,
            backend.chats.singleWhere((chat) => chat.seed == 'as56').id,
          );
        },
      );

      testWidgets(
        "when its first message is sent to a server at the app's build, the answer to its start lost on its way, and the server takes it after, "
        'then it went again under the same id, the server starting one chat, which stands in the new chat\'s place (A445).',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await openNewChat(
            tester,
            backend,
            overrides: builds(backend, app: 7, server: 7),
          );
          await sendFirst(tester);

          await deliver(tester);
          takes.complete();
          await deliver(tester);
          await settle(tester);

          final started = backend.chats.where((chat) => chat.seed == 'as56');
          expect(
            [
              backend.noteSendIds.length,
              backend.noteSendIds.toSet().length,
              started.length,
              containerOf(tester).read(openChatIdProvider),
            ],
            [2, 1, 1, started.single.id],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Search open on the desktop, and a new chat opened from it, the server holding its start, and its chats' list trailing its answer, "
    'when its first message is sent, Search is opened and its agent starts, '
    'then its row stays before the list brings its chat, the message its line (A425).',
    (tester) async {
      final backend = _ChatsTrail();
      final held = holdLaunches(backend);
      await openNewChat(tester, backend);
      await sendFirst(tester);
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      backend.trails = true;

      held.complete();
      await deliver(tester);
      await settle(tester);

      expect(rowReads(tester, 'New chat').line, words);
    },
  );

  testWidgets(
    'Given Search open on the desktop, and a new chat opened from it, the server holding its start, and the new chat\'s model coming after its row, '
    'when its first message is sent and its agent starts, '
    'then the list holds one row for it while its model is on its way (A425).',
    (tester) async {
      final backend = _ModelsTrail();
      final held = holdLaunches(backend);
      await openNewChat(tester, backend);
      backend.trails = true;
      await sendFirst(tester);

      held.complete();
      await deliver(tester);
      await settle(tester);
      final error = tester.takeException();
      final rows = tester
          .widgetList<ChatRow>(find.byType(ChatRow))
          .where((row) => row.chat.name == 'New chat')
          .length;

      expect((rows: rows, error: error), (rows: 1, error: null));
    },
  );

  group(
    'Given Search open on the desktop, Release plan started from it with "Plan the release.", the answer to its start lost on its way, and Release notes then opened from Search,',
    () {
      late FakeBackend backend;
      late Completer<void> held;

      setUp(() => backend = FakeBackend(chats: ChatState.atRest));

      /// Starts Release plan, its answer lost, then opens Release notes
      /// from Search and names it.
      Future<void> afterReleasePlan(WidgetTester tester) async {
        held = holdLaunches(backend);
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          seeds: seedsInTurn(['as56', 'b7k2']),
        );
        await showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await settle(tester);
        await nameNewChat(tester, 'Release plan');
        await sendFromComposer(tester, 'Plan the release.');
        await tester.pump();
        held.completeError(TimeoutException('the first launch'));
        await deliver(tester);
        await showChat(tester, ChatState.search.id);
        await settle(tester);
        await tapPlus(tester);
        await settle(tester);
        await nameNewChat(tester, 'Release notes');
      }

      testWidgets(
        'when its first message is sent, its start answered, and 10 s pass, '
        'then Release plan\'s row says On its way, its message its line (A425).',
        (tester) async {
          await afterReleasePlan(tester);
          backend.launchesAfter = null;

          await sendFromComposer(tester, 'Draft the release notes.');
          await tester.pump();
          await deliver(tester);
          await tester.pump(Acts.wait);
          await settle(tester);

          expect(rowReads(tester, 'Release plan'), (
            line: 'Plan the release.',
            time: 'On its way',
          ));
        },
      );

      testWidgets(
        'when its first message is sent, the answer to its start lost too, and 10 s pass, '
        'then both rows say On its way, each its own message its line (A425).',
        (tester) async {
          await afterReleasePlan(tester);
          final second = holdLaunches(backend);

          await sendFromComposer(tester, 'Draft the release notes.');
          await tester.pump();
          second.completeError(TimeoutException('the second launch'));
          await deliver(tester);
          await tester.pump(Acts.wait);
          await settle(tester);

          expect(
            (
              plan: rowReads(tester, 'Release plan'),
              notes: rowReads(tester, 'Release notes'),
            ),
            (
              plan: (line: 'Plan the release.', time: 'On its way'),
              notes: (line: 'Draft the release notes.', time: 'On its way'),
            ),
          );
        },
      );
    },
  );
}

/// The made-up chats at rest, no list of them told once [trails], as a
/// list that trails the launch's answer.
class _ChatsTrail extends FakeBackend {
  _ChatsTrail() : super(chats: ChatState.atRest);

  bool trails = false;

  @override
  Stream<List<Chat>> watchChats() => super.watchChats().where((_) => !trails);
}

/// The made-up chats at rest, no chat's whole model told once [trails], as
/// a model that trails its chat's row.
class _ModelsTrail extends FakeBackend {
  _ModelsTrail() : super(chats: ChatState.atRest);

  bool trails = false;

  @override
  Stream<ChatModelChange> watchModels({
    LargestChatView? view,
    Map<ChatId, String> Function()? holds,
    ChatId? Function()? opens,
    ValueListenable<bool>? rests,
  }) => super
      .watchModels(view: view, holds: holds, opens: opens, rests: rests)
      .where((change) => !(trails && change is ChatModelWhole));
}
