import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/project_kept.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'pages_test.dart' show ruleNote, ruleReply, v2Entry;
import 'project_kept_wire_test.dart' show decisionsPageHeld, p9Held;
import 'server_backend_test.dart' show backendOver, heard;

// The app takes each record as its card reads it (S527; chat-open/p2 A): it
// names cards on the chats' models' stream and on a project's kept list,
// and takes what moved of a record it holds since as a move of that record
// alone: its row, its version, its thread's entries after those it holds,
// its questions.

/// Your note on P9, at 14:30 UTC, as its card reads it: none of its words.
wire.DecisionEntry p9NoteCard() => wire.DecisionEntry(
  id: 'n1',
  kind: wire.DecisionEntryKind.note,
  at: DateTime.utc(2026, 11, 6, 14, 30),
);

/// [entry] as its card reads it: none of its words.
wire.PageEntry cardOf(wire.PageEntry entry) =>
    entry.copyWith(element: null, words: null, text: null);

void main() {
  group('Given the app over the server,', () {
    late FakeApi api;

    setUp(() => api = FakeApi());

    test("when it opens the chats' models' stream, "
        'then it names cards (S527).', () async {
      heard(backendOver(api).watchModels());
      await pumpEventQueue();

      expect(api.modelsCards, [true]);
    });

    test("when it watches kestrel's kept list, "
        'then it names cards (S527).', () async {
      heard(backendOver(api).watchProjectKept(const ProjectId(3)));
      await pumpEventQueue();

      expect(api.artifactsCards, {
        3: [true],
      });
    });
  });

  group("Given the chats' models' stream open,", () {
    late FakeApi api;
    late List<ChatModelChange> changes;

    setUp(() async {
      api = FakeApi();
      changes = heard(backendOver(api).watchModels());
      await pumpEventQueue();
    });

    test(
      "when the server tells what moved of Design pages' P9, its row now settled and your note after its thread, "
      'then the app hears a move of P9 alone, with its row settled and your note.',
      () async {
        api.modelStreams.last.add(
          wire.ChatModelEvent(
            kind: wire.ChatModelEventKind.decisionMoved,
            chatId: 3,
            decisionMove: wire.ChatDecisionMove(
              decisionId: 9,
              decision: p9Held(wire.DecisionState.settled).decision,
              entries: [p9NoteCard()],
            ),
          ),
        );
        await pumpEventQueue();

        expect(
          [
            for (final change in changes)
              if (change case ChatDecisionMoved(:final chat, :final move))
                (
                  chat,
                  move.id,
                  move.decision?.state,
                  move.version,
                  move.entries.map((entry) => entry.id).join(' '),
                ),
          ],
          [
            (
              const ChatId(3),
              const DecisionId(9),
              DecisionState.settled,
              null,
              'n1',
            ),
          ],
        );
      },
    );

    test(
      "when the server tells what moved of Design pages' decisions page, the agent's reply after its thread and the records it points at on their way, "
      'then the app hears a move of the page alone, with the reply, its row and questions as they stood, and its records on their way.',
      () async {
        api.modelStreams.last.add(
          wire.ChatModelEvent(
            kind: wire.ChatModelEventKind.pageMoved,
            chatId: 3,
            pageMove: wire.ChatPageMove(
              pageId: 1,
              entries: [cardOf(ruleReply())],
            ),
            follows: [wire.ChatModelPart.records],
          ),
        );
        await pumpEventQueue();

        expect(
          [
            for (final change in changes)
              if (change case ChatPageMoved(
                :final chat,
                :final move,
                :final follows,
              ))
                (
                  chat,
                  move.id,
                  move.page,
                  move.questions,
                  move.entries.map((entry) => entry.id).join(' '),
                  follows.join(' '),
                ),
          ],
          [
            (
              const ChatId(3),
              const PageId(1),
              null,
              null,
              'n3',
              '${ModelPart.records}',
            ),
          ],
        );
      },
    );
  });

  group(
    "Given kestrel's kept list, its snapshot come as cards: the decisions page, your note and v2 with none of their words, asking P9, waiting,",
    () {
      late FakeApi api;
      late Heard<ProjectKept> kept;

      setUp(() async {
        api = FakeApi();
        kept = Heard(backendOver(api).watchProjectKept(const ProjectId(3)));
        await pumpEventQueue();
        api.artifactsStreams[3]!.last.add(
          wire.ArtifactsEvent(
            kind: wire.ArtifactsEventKind.snapshot,
            artifacts: [],
            pages: [
              decisionsPageHeld([
                cardOf(ruleNote()),
                cardOf(v2Entry()),
              ]).copyWith(version: null),
            ],
            questions: [p9Held(wire.DecisionState.waiting)],
          ),
        );
        await kept.next;
      });

      test(
        "when the server tells what moved of the decisions page, the agent's reply after its thread, "
        'then the app holds your note with its reply the last word.',
        () async {
          api.artifactsStreams[3]!.last.add(
            wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.pageMoved,
              pageMove: wire.ChatPageMove(
                pageId: 1,
                entries: [cardOf(ruleReply())],
              ),
            ),
          );
          final now = await kept.next;

          expect(
            [
              for (final note in now.pages[const PageId(1)]!.view!.notes)
                (note.id, note.lastWord?.kind),
            ],
            [('n1', PageEntryKind.reply)],
          );
        },
      );

      test('when the server tells what moved of P9, its row now settled, '
          'then the app holds P9 settled.', () async {
        api.artifactsStreams[3]!.last.add(
          wire.ArtifactsEvent(
            kind: wire.ArtifactsEventKind.questionMoved,
            questionMove: wire.ChatDecisionMove(
              decisionId: 9,
              decision: p9Held(wire.DecisionState.settled).decision,
            ),
          ),
        );
        final now = await kept.next;

        expect(
          now.questions[const DecisionId(9)]!.decision.state,
          DecisionState.settled,
        );
      });
    },
  );
}
