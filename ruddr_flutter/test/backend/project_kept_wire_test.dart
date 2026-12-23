import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/project_kept.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'pages_test.dart'
    show decisionsPageRow, ruleNote, ruleReply, shellPageRow, v2Entry;
import 'server_backend_test.dart' show backendOver;

// A project's kept pages from the server (S173's projects.watchArtifacts):
// every page of its chats that its agent hasn't dropped, an archived
// chat's too, as a chat's model holds it, and the questions asked on them,
// in its snapshot, then each page and question as it moves, one dropped
// leaving.

/// The decisions page at v2 as a chat's model holds it, its thread
/// [thread], asking P9, [droppedAt] its agent's drop when given.
wire.ChatPageState decisionsPageHeld(
  List<wire.PageEntry> thread, {
  DateTime? droppedAt,
}) => wire.ChatPageState(
  page: decisionsPageRow().copyWith(droppedAt: droppedAt),
  version: wire.PageVersion(
    pageId: 1,
    version: 2,
    file: 'design/decisions/index.html',
    files: ['design/decisions/index.html'],
    missing: [],
  ),
  thread: thread,
  unread: [],
  questions: [9],
);

/// The shell page at v1 as a chat's model holds it, [droppedAt] its
/// agent's drop when given.
wire.ChatPageState shellPageHeld({DateTime? droppedAt}) => wire.ChatPageState(
  page: shellPageRow().copyWith(droppedAt: droppedAt),
  version: wire.PageVersion(
    pageId: 2,
    version: 1,
    file: 'design/shell/index.html',
    files: ['design/shell/index.html'],
    missing: [],
  ),
  thread: [],
  unread: [],
  questions: [],
);

/// P9, asked on the decisions page, in [state], as a chat's model holds it.
wire.ChatDecision p9Held(wire.DecisionState state) => wire.ChatDecision(
  decision: wire.Decision(
    id: 9,
    projectId: 3,
    topic: 'decisions-page',
    code: 'p9',
    chatId: 3,
    state: state,
    kind: wire.DecisionKind.one,
    latestVersion: 1,
    folder: 'decisions/3/decisions-page/p9',
    openedAt: DateTime.utc(2026, 11, 6, 14, 20),
    pageAt: '#d-card',
  ),
  version: wire.DecisionVersion(
    decisionId: 9,
    version: 1,
    blocks: [],
    captures: [],
  ),
  thread: [],
);

void main() {
  /// The snapshot of kestrel's kept list: the decisions page, with your note
  /// and v2 and asking P9, waiting, and the shell page.
  wire.ArtifactsEvent kestrelsSnapshot() => wire.ArtifactsEvent(
    kind: wire.ArtifactsEventKind.snapshot,
    artifacts: [],
    pages: [
      decisionsPageHeld([ruleNote(), v2Entry()]),
      shellPageHeld(),
    ],
    questions: [p9Held(wire.DecisionState.waiting)],
  );

  group("Given the server watching kestrel's kept list,", () {
    late FakeApi api;
    late Heard<ProjectKept> kept;

    setUp(() async {
      api = FakeApi();
      kept = Heard(backendOver(api).watchProjectKept(const ProjectId(3)));
      await pumpEventQueue();
    });

    test(
      'when its snapshot comes, holding the decisions page, with your note and v2 and asking P9, waiting, and the shell page, '
      'then the app holds the decisions page and the shell page, in that order, and P9, waiting.',
      () async {
        api.artifactsStreams[3]!.last.add(kestrelsSnapshot());
        final now = await kept.next;

        expect(
          [
            [...now.pages.keys],
            [
              for (final question in now.questions.values)
                (question.decision.id, question.decision.state),
            ],
          ],
          [
            [const PageId(1), const PageId(2)],
            [(const DecisionId(9), DecisionState.waiting)],
          ],
        );
      },
    );
  });

  group(
    "Given the server watching kestrel's kept list, its snapshot come, holding the decisions page, with your note and v2 and asking P9, waiting, and the shell page,",
    () {
      late FakeApi api;
      late Heard<ProjectKept> kept;

      setUp(() async {
        api = FakeApi();
        kept = Heard(backendOver(api).watchProjectKept(const ProjectId(3)));
        await pumpEventQueue();
        api.artifactsStreams[3]!.last.add(kestrelsSnapshot());
        await kept.next;
      });

      test(
        "when the decisions page comes again with its agent's reply in your note, "
        'then the app holds your note with its reply the last word.',
        () async {
          api.artifactsStreams[3]!.last.add(
            wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.page,
              page: decisionsPageHeld([ruleNote(), v2Entry(), ruleReply()]),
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

      test(
        'when the shell page comes again, its row saying its agent dropped it, '
        'then the app holds the decisions page alone.',
        () async {
          api.artifactsStreams[3]!.last.add(
            wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.page,
              page: shellPageHeld(droppedAt: DateTime.utc(2026, 11, 6, 16)),
            ),
          );
          final now = await kept.next;

          expect(now.pages.keys, [const PageId(1)]);
        },
      );

      test(
        'when the decisions page comes again, its row saying its agent dropped it, '
        'then the app holds neither it nor P9, asked on it.',
        () async {
          api.artifactsStreams[3]!.last.add(
            wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.page,
              page: decisionsPageHeld([
                ruleNote(),
                v2Entry(),
              ], droppedAt: DateTime.utc(2026, 11, 6, 16)),
            ),
          );
          final now = await kept.next;

          expect(
            [
              [...now.pages.keys],
              [...now.questions.keys],
            ],
            [
              [const PageId(2)],
              <DecisionId>[],
            ],
          );
        },
      );

      group("when a chat's artifacts change,", () {
        late ProjectKept before;
        late ProjectKept now;

        setUp(() async {
          before = kept.said.last;
          api.artifactsStreams[3]!.last.add(
            wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.changed,
              chatId: 3,
              artifacts: [],
            ),
          );
          now = await kept.next;
        });

        test(
          'then the pages and the questions the app holds are the very ones held before, so no reader of them reads again.',
          () {
            expect(
              [now.pages, now.questions],
              [same(before.pages), same(before.questions)],
            );
          },
        );
      });

      test('when P9 comes again, settled, '
          'then the app holds P9 settled.', () async {
        api.artifactsStreams[3]!.last.add(
          wire.ArtifactsEvent(
            kind: wire.ArtifactsEventKind.question,
            question: p9Held(wire.DecisionState.settled),
          ),
        );
        final now = await kept.next;

        expect(
          now.questions[const DecisionId(9)]?.decision.state,
          DecisionState.settled,
        );
      });
    },
  );
}
