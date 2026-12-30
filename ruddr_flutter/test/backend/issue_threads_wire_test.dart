import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Backend, Refused;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart' show DraftPlace;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart' show issueNotePath;
import 'package:ruddr_flutter/src/model/quoted_words.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'pages_test.dart'
    show decisionsPageRow, pageChangedTo, pageEntryCame, pagesOf;
import 'server_backend_test.dart' show backendOver;

// An issue's threads on the wire (S591; A429's margin and box over the
// server's `issues` and `pages` endpoints): its page, on the one watch every
// page comes on; your first note and the chat it joins, by a give or a
// start; Draft reply; what its box holds; and a note whose words GitHub
// moved or lost.

/// harbor's id on the server.
const harbor = 3;

/// Search's id on the server.
const search = 2;

/// harbor's issue #7's page, held by no chat.
wire.Page issuePageRow({int chatId = 0}) => wire.Page(
  id: 9,
  projectId: harbor,
  topic: 'issue-harbor-7',
  chatId: chatId,
  file: '',
  folder: '',
  latestVersion: 1,
  kind: wire.PageKind.issue,
  issue: 7,
  repository: 'harbor-dev/harbor',
  title: '#7 Dredge the channel',
  openedAt: DateTime.utc(2026, 12, 3, 8),
  heldSince: DateTime.utc(2026, 12, 3, 8),
);

/// Your note on silt in the comment 701 of #7, the server having found its
/// words at [movedTo], or gone at [goneAt].
wire.PageEntry siltNote({int? movedTo, DateTime? goneAt}) => wire.PageEntry(
  id: 'n1',
  kind: wire.PageEntryKind.note,
  at: DateTime.utc(2026, 12, 3, 9),
  path: 'comment-701',
  element: 'comment-701',
  words: wire.QuotedWords(text: 'silt', start: 12),
  text: 'How deep?',
  movedTo: movedTo,
  goneAt: goneAt,
);

/// Each of [pages] by its topic.
String topicsOf(List<AgentPage> pages) =>
    [for (final page in pages) page.topic].join(', ');

void main() {
  group("Given the window hearing the agents' pages and the issues',", () {
    late FakeApi api;
    late Backend backend;
    late Heard<List<AgentPage>> agents;
    late Heard<List<AgentPage>> issues;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
      agents = Heard(backend.watchAgentPages());
      issues = Heard(backend.watchIssuePages());
    });

    test("when the server's snapshot comes with the decisions page and #7's, "
        'then each list has its own, off one watch.', () async {
      api.pageLists.last.add(pagesOf([decisionsPageRow(), issuePageRow()]));
      await pumpEventQueue();

      expect(
        (
          agents: topicsOf(agents.said.single),
          issues: topicsOf(issues.said.single),
          watches: api.pageLists.length,
        ),
        (agents: 'decisions-page', issues: 'issue-harbor-7', watches: 1),
      );
    });

    test(
      "when the server's snapshot comes with #7's, "
      "then its page says its repository, harbor-dev/harbor's (A751).",
      () async {
        api.pageLists.last.add(pagesOf([issuePageRow()]));
        await pumpEventQueue();

        expect(issues.said.single.single.repository, 'harbor-dev/harbor');
      },
    );

    test(
      "when the server's snapshot comes without #7's, the pages are read again and the next one has it, "
      "then the issues' pages are told again with #7's, and the read is done (A751).",
      () async {
        api.pageLists.last.add(pagesOf([decisionsPageRow()]));
        await pumpEventQueue();
        var done = false;

        final read = backend.readPagesAgain().then((_) => done = true);
        await pumpEventQueue();
        final before = done;
        api.pageLists.last.add(pagesOf([decisionsPageRow(), issuePageRow()]));
        await read;
        await pumpEventQueue();

        expect(
          (
            told: [for (final pages in issues.said) topicsOf(pages)].join('|'),
            before: before,
            watches: api.pageLists.length,
          ),
          (told: '|issue-harbor-7', before: false, watches: 2),
        );
      },
    );

    test("when Search takes #7's page after the snapshot, "
        "then the issues' pages are told, and the agents' aren't.", () async {
      api.pageLists.last.add(pagesOf([decisionsPageRow(), issuePageRow()]));
      await pumpEventQueue();

      api.pageLists.last.add(pageChangedTo(issuePageRow(chatId: search)));
      await pumpEventQueue();

      expect(
        (agents: agents.said.length, issue: issues.said.last.single.chat),
        (agents: 1, issue: const ChatId(search)),
      );
    });
  });

  test(
    "Given the window hearing the agents' pages, the decisions page and #7's come, "
    "when it hears the issues' too, "
    "then they start on #7's.",
    () async {
      final api = FakeApi();
      final backend = backendOver(api);
      Heard(backend.watchAgentPages());
      api.pageLists.last.add(pagesOf([decisionsPageRow(), issuePageRow()]));
      await pumpEventQueue();

      final issues = Heard(backend.watchIssuePages());
      await pumpEventQueue();

      expect(topicsOf(issues.said.single), 'issue-harbor-7');
    },
  );

  test(
    "Given the window hearing the agents' pages, whose watch the server refused, "
    "when it hears the issues' too, "
    'then the watch opens again for both.',
    () async {
      final api = FakeApi();
      final backend = backendOver(api);
      final agents = <List<AgentPage>>[];
      final hearing = backend.watchAgentPages().listen(
        agents.add,
        onError: (Object _) {},
      );
      addTearDown(hearing.cancel);
      await pumpEventQueue();
      api.pageLists.last.addError(
        wire.AgentException(
          kind: wire.AgentErrorKind.failed,
          message: 'Your pages are being moved.',
        ),
      );
      await pumpEventQueue();

      final issues = Heard(backend.watchIssuePages());
      await pumpEventQueue();
      api.pageLists.last.add(pagesOf([decisionsPageRow(), issuePageRow()]));
      await pumpEventQueue();

      expect(
        (
          watches: api.pageLists.length,
          agents: topicsOf(agents.single),
          issues: topicsOf(issues.said.single),
        ),
        (watches: 2, agents: 'decisions-page', issues: 'issue-harbor-7'),
      );
    },
  );

  test(
    "Given the window hearing the agents' pages, none yet, and then the server's refusal of their watch, "
    "when it hears the issues' too, and the server tells that there are none, "
    "then the agents' list hears it too, after the refusal.",
    () async {
      final api = FakeApi();
      final backend = backendOver(api);
      final agents = <String>[];
      final hearing = backend.watchAgentPages().listen(
        (pages) => agents.add('${pages.length} pages'),
        onError: (Object _) => agents.add('refused'),
      );
      addTearDown(hearing.cancel);
      await pumpEventQueue();
      api.pageLists.last.add(pagesOf([]));
      await pumpEventQueue();
      api.pageLists.last.addError(
        wire.AgentException(
          kind: wire.AgentErrorKind.failed,
          message: 'Your pages are being moved.',
        ),
      );
      await pumpEventQueue();

      Heard(backend.watchIssuePages());
      await pumpEventQueue();
      api.pageLists.last.add(pagesOf([]));
      await pumpEventQueue();

      expect(agents, ['0 pages', 'refused', '0 pages']);
    },
  );

  group(
    "Given #7's page on the server, a note on silt in its comment 701,",
    () {
      late FakeApi api;
      late Heard<AgentPageView> views;

      setUp(() async {
        api = FakeApi();
        views = Heard(backendOver(api).watchAgentPage(const PageId(9)));
        api.pageViews[9]!.last.add(
          wire.PageViewEvent(
            kind: wire.PageViewEventKind.snapshot,
            thread: [siltNote()],
          ),
        );
        await views.next;
      });

      test('when an edit on GitHub moved silt to 40, '
          'then the note has it there.', () async {
        api.pageViews[9]!.last.add(pageEntryCame(siltNote(movedTo: 40)));
        final view = await views.next;

        expect(view.thread.single.movedTo, 40);
      });

      test(
        'when an edit on GitHub took silt out, '
        "then the note says when it was found gone, its thread staying.",
        () async {
          final gone = DateTime.utc(2026, 12, 4, 9);

          api.pageViews[9]!.last.add(pageEntryCame(siltNote(goneAt: gone)));
          final view = await views.next;

          expect(view.thread.single.goneAt, gone);
        },
      );
    },
  );

  group('Given harbor on the server,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() {
      api = FakeApi()..issuePage = issuePageRow();
      backend = backendOver(api);
    });

    test('when #7 is opened, '
        "then the app has its page, #7's, held by no chat.", () async {
      final page = await backend.openIssue(const ProjectId(harbor), 7);

      expect(api.calls.last, ['openIssue', harbor, 7]);
      expect(
        (page.id, page.kind, page.issue, page.chat),
        (const PageId(9), PageKind.issue, 7, null),
      );
    });

    test("when #7 is opened and the server doesn't have it, "
        'then the app says so in its words.', () async {
      api.issueRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'harbor has no #7',
      );

      final error = await backend
          .openIssue(const ProjectId(harbor), 7)
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(error, isA<Refused>());
    });

    test(
      'when How deep? is your first note on silt in #7, asking Search for a draft of your reply, '
      'then the server is asked to give #7 to Search with it, once by its id.',
      () async {
        await backend.noteToIssue(
          const ProjectId(harbor),
          7,
          const ChatId(search),
          path: 'comment-701',
          words: 'How deep?',
          quoted: const QuotedWords(text: 'silt', start: 12),
          drafts: true,
          sendId: 'w1-4',
        );

        expect(api.calls.last, [
          'noteToIssue',
          harbor,
          7,
          search,
          'comment-701',
          'How deep?',
          ['words', 'silt', 12],
          {'draft': true},
          'sendId: w1-4',
        ]);
      },
    );

    test(
      'when Start gives #7 to a new coordinator with How deep? as your first note on silt, '
      'then the server is asked for both in one call, once by its id.',
      () async {
        await backend.startIssueCoordinator(
          const ProjectId(harbor),
          7,
          kind: AgentKind.claude,
          ask: 'Work on #7.',
          seed: 'aa61',
          note: (
            path: 'comment-701',
            words: 'How deep?',
            quoted: const QuotedWords(text: 'silt', start: 12),
            images: const [],
            chips: const [],
            drafts: false,
          ),
          sendId: 'w1-5',
        );

        expect(api.calls.last, [
          'startIssueCoordinator',
          harbor,
          7,
          wire.AgentKind.claude,
          '',
          'Work on #7.',
          'aa61',
          null,
          null,
          null,
          'comment-701',
          'How deep?',
          ['words', 'silt', 12],
          {'draft': false},
          'sendId: w1-5',
        ]);
      },
    );

    test(
      'when Start gives #7 to Search, '
      'then the server is given its id with it, so that it goes once.',
      () async {
        await backend.giveIssue(
          const ProjectId(harbor),
          7,
          const ChatId(search),
          'Work on #7.',
          sendId: 'w1-6',
        );

        expect(api.calls.last, [
          'giveIssue',
          harbor,
          7,
          search,
          'Work on #7.',
          'sendId: w1-6',
        ]);
      },
    );

    test(
      "when Draft reply is asked in note n1's thread on #7 with Keep it short, "
      'then the server is asked for it there, and the entry asks for a draft.',
      () async {
        final entry = await backend.askIssueDraft(
          const ProjectId(harbor),
          7,
          'n1',
          'Keep it short.',
          sendId: 'w1-7',
        );

        expect(api.calls.last, [
          'askIssueDraft',
          harbor,
          7,
          'n1',
          'Keep it short.',
          'sendId: w1-7',
        ]);
        expect((entry.note, entry.asksDraft), ('n1', true));
      },
    );

    test(
      "when a note on #7 goes from its box with the draft numbered 4, "
      'then the server is told which draft it takes (the coordinator on A622, round 2).',
      () async {
        await backend.noteOnPage(
          const PageId(search),
          version: 1,
          path: issueNotePath,
          text: issueNotePath,
          address: '',
          words: 'Why May?',
          box: DraftPlace.issue(
            const ProjectId(harbor),
            7,
            'harbor-dev/harbor',
          ).taking(4),
        );

        expect(api.draftsTaken, [4]);
      },
    );

    test(
      "when a note on #7 goes from its box, and one that waited for the server goes naming none, "
      'then the server is told that the second alone leaves the box as it is.',
      () async {
        Future<PageEntry> noted(String words, DraftPlace? box) =>
            backend.noteOnPage(
              const PageId(search),
              version: 1,
              path: issueNotePath,
              text: issueNotePath,
              address: '',
              words: words,
              box: box,
            );

        await noted(
          'Why May?',
          DraftPlace.issue(const ProjectId(harbor), 7, 'harbor-dev/harbor'),
        );
        await noted('And June?', null);

        expect(api.keptDrafts, ['And June?']);
      },
    );

    test("when Ask for a log is kept in #7's box in harbor-dev/harbor, "
        "then the server keeps it with that repository's #7.", () async {
      await backend.setIssueDraft(
        const ProjectId(harbor),
        7,
        'Ask for a log',
        repository: 'harbor-dev/harbor',
      );

      expect(api.calls.last, [
        'setIssueDraft',
        harbor,
        7,
        'Ask for a log',
        false,
        'harbor-dev/harbor',
      ]);
    });

    test(
      "when Ask for a log is kept in #7's box on its Note, "
      "then the server keeps it on that side, and the app has the draft's number.",
      () async {
        final draft = await backend.setIssueDraft(
          const ProjectId(harbor),
          7,
          'Ask for a log',
          note: true,
        );

        expect(api.calls.last, [
          'setIssueDraft',
          harbor,
          7,
          'Ask for a log',
          true,
        ]);
        expect((draft.text, draft.version), ('Ask for a log', 4));
      },
    );

    test("when your edit of the reply that waits is kept in #7's box, "
        'then the server is told that it is one (A620).', () async {
      await backend.setIssueDraft(
        const ProjectId(harbor),
        7,
        'Fixed by #11, today.',
        extra: '{"edits":"2026-12-03T09:00:00.000Z"}',
      );

      expect(api.calls.last, [
        'setIssueDraft',
        harbor,
        7,
        'Fixed by #11, today.',
        false,
        '{"edits":"2026-12-03T09:00:00.000Z"}',
      ]);
    });
  });
}
