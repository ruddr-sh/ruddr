import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/work.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/images.dart';
import 'server_backend_test.dart' show backendOver;

/// The decisions page's row as the server lists it: Design pages' page in
/// kestrel, opened at 13:58 UTC, at [latestVersion], seen up to v1, with a
/// reply you haven't seen.
wire.Page decisionsPageRow({int latestVersion = 2}) => wire.Page(
  id: 1,
  projectId: 3,
  topic: 'decisions-page',
  chatId: 3,
  file: 'design/decisions/index.html',
  folder: 'pages/3/decisions-page',
  latestVersion: latestVersion,
  openedAt: DateTime.utc(2026, 11, 6, 13, 58),
  heldSince: DateTime.utc(2026, 11, 6, 13, 58),
  seenVersion: 1,
  replyUnseen: true,
  title: 'Decisions page',
);

/// The shell page's row: Design pages' too, opened after it, at v1.
wire.Page shellPageRow() => wire.Page(
  id: 2,
  projectId: 3,
  topic: 'shell',
  chatId: 3,
  file: 'design/shell/index.html',
  folder: 'pages/3/shell',
  latestVersion: 1,
  openedAt: DateTime.utc(2026, 11, 6, 15, 10),
  heldSince: DateTime.utc(2026, 11, 6, 15, 10),
);

/// The pages' snapshot of [rows].
wire.PageEvent pagesOf(List<wire.Page> rows) =>
    wire.PageEvent(kind: wire.PageEventKind.snapshot, pages: rows);

/// [row], changed or new.
wire.PageEvent pageChangedTo(wire.Page row) =>
    wire.PageEvent(kind: wire.PageEventKind.changed, page: row);

/// Your note on the decisions page's seventh rule, at the card's state, on
/// v1, at 14:02 UTC.
wire.PageEntry ruleNote() => wire.PageEntry(
  id: 'n1',
  kind: wire.PageEntryKind.note,
  at: DateTime.utc(2026, 11, 6, 14, 2),
  version: 1,
  path: '#rules > li:nth-child(3)',
  element: "Try it opens that option in the App tab, at the bar's state.",
  address: '#d-card',
  text: 'Could Try it open an overlay instead?',
);

/// v2, which answers the note and opens P9, as its thread has it.
wire.PageEntry v2Entry() => wire.PageEntry(
  kind: wire.PageEntryKind.version,
  at: DateTime.utc(2026, 11, 6, 14, 20),
  version: 2,
  answers: ['n1'],
  questions: ['p9'],
  missing: ['design/decisions/app.css'],
  upTo: 1,
);

/// Your words in the note's thread after v2, at 14:31 UTC.
wire.PageEntry ruleWrite() => wire.PageEntry(
  id: 'n2',
  kind: wire.PageEntryKind.write,
  at: DateTime.utc(2026, 11, 6, 14, 31),
  note: 'n1',
  text: 'And on the phone?',
);

/// The agent's reply in the note's thread, at 14:25 UTC.
wire.PageEntry ruleReply() => wire.PageEntry(
  id: 'n3',
  kind: wire.PageEntryKind.reply,
  at: DateTime.utc(2026, 11, 6, 14, 25),
  note: 'n1',
  text: 'An overlay, yes: v3 draws it.',
);

/// Your read of the note's replies up to the agent's, at 14:26 UTC.
wire.PageEntry ruleRead() => wire.PageEntry(
  kind: wire.PageEntryKind.read,
  at: DateTime.utc(2026, 11, 6, 14, 26),
  note: 'n1',
  upTo: 3,
);

/// The decisions page's v2 as pages.get gives it: its file, the file it
/// names that wasn't there, its thread, your note and v2, and [unread], the
/// notes with a reply you haven't read.
wire.PageViewEvent v2Snapshot({
  List<wire.PageEntry>? thread,
  List<String> unread = const [],
}) => wire.PageViewEvent(
  kind: wire.PageViewEventKind.snapshot,
  version: wire.PageVersion(
    pageId: 1,
    version: 2,
    file: 'design/decisions/index.html',
    files: ['design/decisions/index.html'],
    missing: ['design/decisions/app.css'],
  ),
  thread: thread ?? [ruleNote(), v2Entry()],
  seenVersion: 1,
  unread: unread,
);

/// [entry], new in the page's thread.
wire.PageViewEvent pageEntryCame(wire.PageEntry entry) =>
    wire.PageViewEvent(kind: wire.PageViewEventKind.entry, entry: entry);

void main() {
  group(
    'Given the server listing the decisions page and the shell page, in the order they were opened,',
    () {
      late FakeApi api;
      late Heard<List<AgentPage>> lists;

      setUp(() {
        api = FakeApi();
        lists = Heard(backendOver(api).watchAgentPages());
      });

      test('when their snapshot comes, '
          'then the app lists both, the decisions page first.', () async {
        api.pageLists.last.add(pagesOf([decisionsPageRow(), shellPageRow()]));
        final listed = await lists.next;

        expect(
          [for (final page in listed) page.topic],
          ['decisions-page', 'shell'],
        );
      });

      test(
        'when their snapshot comes, '
        'then the decisions page is as its row has it: in kestrel, from Design pages, its file, at v2, opened at 13:58 UTC, seen up to v1, with a reply unseen and its title.',
        () async {
          api.pageLists.last.add(pagesOf([decisionsPageRow(), shellPageRow()]));
          final listed = await lists.next;

          expect(
            listed.first,
            AgentPage(
              id: const PageId(1),
              project: const ProjectId(3),
              topic: 'decisions-page',
              chat: const ChatId(3),
              file: 'design/decisions/index.html',
              latestVersion: 2,
              openedAt: DateTime.utc(2026, 11, 6, 13, 58),
              seenVersion: 1,
              replyUnseen: true,
              title: 'Decisions page',
            ),
          );
        },
      );

      test('when the decisions page is published after their snapshot, '
          'then it keeps its place, first, at v3.', () async {
        api.pageLists.last.add(pagesOf([decisionsPageRow(), shellPageRow()]));
        await lists.next;
        api.pageLists.last.add(
          pageChangedTo(decisionsPageRow(latestVersion: 3)),
        );
        final listed = await lists.next;

        expect(
          [for (final page in listed) (page.topic, page.latestVersion)],
          [('decisions-page', 3), ('shell', 1)],
        );
      });

      test(
        "when its agent drops the decisions page at 14:40 UTC after their snapshot, "
        'then the app keeps it, in its place, dropped at 14:40 UTC.',
        () async {
          api.pageLists.last.add(pagesOf([decisionsPageRow(), shellPageRow()]));
          await lists.next;
          api.pageLists.last.add(
            pageChangedTo(
              decisionsPageRow().copyWith(
                droppedAt: DateTime.utc(2026, 11, 6, 14, 40),
              ),
            ),
          );
          final listed = await lists.next;

          expect(
            [for (final page in listed) (page.topic, page.droppedAt)],
            [
              ('decisions-page', DateTime.utc(2026, 11, 6, 14, 40)),
              ('shell', null),
            ],
          );
        },
      );

      test(
        'when the review of the branch "picker" comes after their snapshot, waiting on you for its answers since 14:05 UTC, '
        'then the app lists it waiting on you for its answers, since 14:05 UTC.',
        () async {
          api.pageLists.last.add(pagesOf([decisionsPageRow(), shellPageRow()]));
          await lists.next;
          api.pageLists.last.add(
            pageChangedTo(
              wire.Page(
                id: 4,
                projectId: 3,
                topic: 'review-picker',
                chatId: 3,
                kind: wire.PageKind.review,
                file: '',
                folder: 'pages/3/review-picker',
                latestVersion: 0,
                openedAt: DateTime.utc(2026, 11, 6, 13, 50),
                heldSince: DateTime.utc(2026, 11, 6, 13, 50),
                title: 'picker',
                waits: wire.WorkWaits.answer,
                waitsSince: DateTime.utc(2026, 11, 6, 14, 5),
              ),
            ),
          );
          final listed = await lists.next;

          expect(
            [
              for (final page in listed)
                if (page.review) (page.waitsOnYou, page.waitsOnYouSince),
            ],
            [(WorkWaits.answer, DateTime.utc(2026, 11, 6, 14, 5))],
          );
        },
      );

      test('when a page opens after their snapshot, '
          'then it is listed last.', () async {
        api.pageLists.last.add(pagesOf([decisionsPageRow(), shellPageRow()]));
        await lists.next;
        api.pageLists.last.add(
          pageChangedTo(
            shellPageRow().copyWith(id: 3, topic: 'review', file: 'r.html'),
          ),
        );
        final listed = await lists.next;

        expect(
          [for (final page in listed) page.topic],
          ['decisions-page', 'shell', 'review'],
        );
      });

      test(
        'when the connection drops and the server lists the shell page alone again, '
        'then the app lists the shell page alone.',
        () async {
          api.pageLists.last.add(pagesOf([decisionsPageRow(), shellPageRow()]));
          await lists.next;
          final opened = api.pagesOpened;
          await api.close();
          await opened;
          api.pageLists.last.add(pagesOf([shellPageRow()]));
          final listed = await lists.next;

          expect([for (final page in listed) page.topic], ['shell']);
        },
      );
    },
  );

  test('Given the decisions page on the server, '
      'when the app watches it, '
      "then it asks the server's get for its latest version.", () {
    final api = FakeApi();

    backendOver(api).watchAgentPage(const PageId(1)).listen(null);

    expect(api.pageVersionsAsked, [(1, null)]);
  });

  group("Given the decisions page's stream from the server,", () {
    late FakeApi api;
    late Heard<AgentPageView> views;

    setUp(() {
      api = FakeApi();
      views = Heard(backendOver(api).watchAgentPage(const PageId(1)));
    });

    test(
      'when its snapshot comes, '
      'then its view is v2 with its file, the file it names that was not there, and its thread: your note on the rule, on itself, and v2, which answers it and opens P9.',
      () async {
        api.pageViews[1]!.last.add(v2Snapshot());
        final view = await views.next;

        expect(
          view,
          AgentPageView(
            page: const PageId(1),
            version: 2,
            file: 'design/decisions/index.html',
            missing: const ['design/decisions/app.css'],
            thread: [
              PageEntry(
                kind: PageEntryKind.note,
                at: DateTime.utc(2026, 11, 6, 14, 2),
                id: 'n1',
                note: 'n1',
                words: 'Could Try it open an overlay instead?',
                version: 1,
                path: '#rules > li:nth-child(3)',
                text:
                    "Try it opens that option in the App tab, at the bar's state.",
                address: '#d-card',
              ),
              PageEntry(
                kind: PageEntryKind.version,
                at: DateTime.utc(2026, 11, 6, 14, 20),
                version: 2,
                answers: const ['n1'],
                opened: const ['p9'],
                upTo: 1,
              ),
            ],
          ),
        );
      },
    );

    test(
      'when its snapshot comes holding an entry of a kind the app does not know, '
      'then its view has the others alone.',
      () async {
        api.pageViews[1]!.last.add(
          v2Snapshot(
            thread: [
              ruleNote(),
              wire.PageEntry(
                kind: wire.PageEntryKind.unknown,
                at: DateTime.utc(2026, 11, 6, 14, 10),
              ),
              v2Entry(),
            ],
          ),
        );
        final view = await views.next;

        expect(
          [for (final entry in view.thread) entry.kind],
          [PageEntryKind.note, PageEntryKind.version],
        );
      },
    );

    test(
      "when its snapshot comes with the agent's reply in the note, which you haven't read, "
      'then its view marks the note.',
      () async {
        api.pageViews[1]!.last.add(
          v2Snapshot(
            thread: [ruleNote(), v2Entry(), ruleReply()],
            unread: ['n1'],
          ),
        );
        final view = await views.next;

        expect(view.unread, {'n1'});
      },
    );

    test("when the agent's reply in the note comes after its snapshot, "
        'then its view marks the note.', () async {
      api.pageViews[1]!.last.add(v2Snapshot());
      await views.next;
      api.pageViews[1]!.last.add(pageEntryCame(ruleReply()));
      final view = await views.next;

      expect(view.unread, {'n1'});
    });

    test(
      "when your read of the note's replies comes after its snapshot marking the note, "
      'then its view no longer marks it.',
      () async {
        api.pageViews[1]!.last.add(
          v2Snapshot(
            thread: [ruleNote(), v2Entry(), ruleReply()],
            unread: ['n1'],
          ),
        );
        await views.next;
        api.pageViews[1]!.last.add(pageEntryCame(ruleRead()));
        final view = await views.next;

        expect(view.unread, isEmpty);
      },
    );

    test('when your words in the note come after its snapshot, '
        'then its view ends its thread with them, in the note.', () async {
      api.pageViews[1]!.last.add(v2Snapshot());
      await views.next;
      api.pageViews[1]!.last.add(pageEntryCame(ruleWrite()));
      final view = await views.next;

      expect(
        (view.thread.last.kind, view.thread.last.note, view.thread.last.words),
        (PageEntryKind.write, 'n1', 'And on the phone?'),
      );
    });

    test(
      'when your words in the note come after its snapshot, carrying a screenshot the server keeps, '
      'then its view ends its thread with them, naming the screenshot by the id the server keeps it by.',
      () async {
        api.pageViews[1]!.last.add(v2Snapshot());
        await views.next;
        api.pageViews[1]!.last.add(
          pageEntryCame(
            ruleWrite().copyWith(
              text: 'And on the phone? [image 1]',
              images: ['20261106T143100.000Z-search-today.png'],
            ),
          ),
        );
        final view = await views.next;

        expect(view.thread.last.words, 'And on the phone? [image 1]');
        expect(view.thread.last.images, [
          '20261106T143100.000Z-search-today.png',
        ]);
      },
    );

    test("when the stream's word of v3 comes before your words, "
        'then the next view is for your words, still of v2.', () async {
      api.pageViews[1]!.last
        ..add(v2Snapshot())
        ..add(
          wire.PageViewEvent(
            kind: wire.PageViewEventKind.version,
            version: wire.PageVersion(
              pageId: 1,
              version: 3,
              file: 'design/decisions/index.html',
              files: ['design/decisions/index.html'],
              missing: [],
            ),
          ),
        )
        ..add(pageEntryCame(ruleWrite()));
      await views.next;
      final view = await views.next;

      expect((view.version, view.thread.last.words), (2, 'And on the phone?'));
    });

    test(
      'when the connection drops after its snapshot, '
      "then the server's next snapshot gives its view again, whole.",
      () async {
        api.pageViews[1]!.last.add(v2Snapshot());
        await views.next;
        final opened = api.pageOpened;
        await api.close();
        await opened;
        api.pageViews[1]!.last.add(
          v2Snapshot(thread: [ruleNote(), v2Entry(), ruleWrite()]),
        );
        final view = await views.next;

        expect(
          [for (final entry in view.thread) entry.kind],
          [PageEntryKind.note, PageEntryKind.version, PageEntryKind.write],
        );
      },
    );
  });

  test("Given a page the server doesn't have, "
      'when the app watches it, '
      "then its watch ends with the server's answer.", () async {
    final api = FakeApi();
    final said = <Object?>[];
    var ended = false;
    final watching = backendOver(api)
        .watchAgentPage(const PageId(7))
        .listen(said.add, onError: said.add, onDone: () => ended = true);
    addTearDown(watching.cancel);
    api.pageViews[7]!.last.addError(
      wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'no page 7',
      ),
    );
    await pumpEventQueue();

    expect(said, [
      isA<Refused>().having(
        (refused) => refused.reason,
        'reason',
        'No page 7.',
      ),
    ]);
    expect(ended, isTrue);
  });

  test("Given the server's kit a rule of its own (S208), "
      'when the app reads the kit, '
      "then it is the server's.", () async {
    final api = FakeApi()..kit = '.dp { color: teal; }';

    final kit = await backendOver(api).pageKit();

    expect(kit, '.dp { color: teal; }');
  });

  group("Given the decisions page's v2 keeping its file on the server,", () {
    late FakeApi api;

    setUp(() {
      api = FakeApi()
        ..pageFiles[(1, 2, 'design/decisions/index.html')] =
            ByteData.sublistView(Uint8List.fromList('<html>'.codeUnits));
    });

    test('when the app reads the file, '
        'then it has its bytes.', () async {
      final bytes = await backendOver(
        api,
      ).agentPageFile(const PageId(1), 2, 'design/decisions/index.html');

      expect(String.fromCharCodes(bytes), '<html>');
    });

    test('when the app reads a file v2 does not keep, '
        "then it is refused, with the server's reason.", () async {
      final refused = await backendOver(api)
          .agentPageFile(const PageId(1), 2, 'design/decisions/app.css')
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(
        refused,
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'It\'s no longer there.',
        ),
      );
    });
  });

  group("Given the decisions page's v2 keeping clip.mp4 on the server,", () {
    late FakeApi api;

    setUp(() => api = FakeApi());

    test('when the app reads its bytes from 6, '
        'then it has the part the server gives.', () async {
      api.fileParts[('clip.mp4', 6, null)] = wire.PageFilePart(
        bytes: ByteData.sublistView(Uint8List.fromList('6789'.codeUnits)),
        size: 10,
        mark: '"a-1"',
      );

      final part = await backendOver(api).agentPageFilePart(
        const PageId(1),
        2,
        'clip.mp4',
        (first: 6, last: null),
      );

      expect(
        (String.fromCharCodes(part!.bytes), part.size, part.mark),
        ('6789', 10, '"a-1"'),
      );
    });

    test('when the app reads a part of it from a server before L557, '
        'then there is none, so the file comes whole.', () async {
      api.fileParts[('clip.mp4', 6, null)] = wire.ServerpodClientNotFound();

      final part = await backendOver(api).agentPageFilePart(
        const PageId(1),
        2,
        'clip.mp4',
        (first: 6, last: null),
      );

      expect(part, isNull);
    });
  });

  group("Given the decisions page's v2 pictured dark on the server,", () {
    late FakeApi api;

    setUp(() {
      api = FakeApi()
        ..pagePictures[(1, 2, true)] = ByteData.sublistView(
          Uint8List.fromList(const [0x52, 0x49, 0x46, 0x46]),
        );
    });

    test('when the app asks for its dark picture, '
        'then it has its bytes.', () async {
      final bytes = await backendOver(
        api,
      ).agentPagePicture(const PageId(1), 2, dark: true);

      expect(bytes, [0x52, 0x49, 0x46, 0x46]);
    });

    test('when the app asks for its light picture, '
        "then it has none, as the server can't picture it.", () async {
      final bytes = await backendOver(
        api,
      ).agentPagePicture(const PageId(1), 2, dark: false);

      expect(bytes, isNull);
    });
  });

  group("Given the server keeping the gallery as the phone's style,", () {
    late FakeApi api;

    setUp(() {
      api = FakeApi()..pagesStyles[true] = wire.PagesStyle.gallery;
    });

    test("when the app asks for the phone's style, "
        'then it is the gallery.', () async {
      final style = await backendOver(api).pagesStyle(phone: true);

      expect(style, PagesStyle.gallery);
    });

    test("when the app asks for the desktop's style, "
        'then it is a list, none being kept for it.', () async {
      final style = await backendOver(api).pagesStyle(phone: false);

      expect(style, PagesStyle.list);
    });

    test("when the app keeps pictures as the desktop's style, "
        'then the server is asked to keep pictures for the desktop.', () async {
      await backendOver(api).keepPagesStyle(PagesStyle.pictures, phone: false);

      expect(api.calls, [
        ['setPagesStyle', false, wire.PagesStyle.pictures],
      ]);
    });
  });

  group('Given the decisions page on the server,', () {
    late FakeApi api;
    late Backend backend;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
    });

    test(
      "when your note on the rule is sent on v2, at the card's state, "
      "then the server is asked to note it, with the rule's path and text, the state, and your words.",
      () async {
        await backend.noteOnPage(
          const PageId(1),
          version: 2,
          path: '#rules > li:nth-child(3)',
          text: "Try it opens that option in the App tab, at the bar's state.",
          address: '#d-card',
          words: 'Could Try it open an overlay instead?',
        );

        expect(api.calls, [
          [
            'notePage',
            1,
            2,
            '#rules > li:nth-child(3)',
            "Try it opens that option in the App tab, at the bar's state.",
            '#d-card',
            'Could Try it open an overlay instead?',
          ],
        ]);
      },
    );

    test(
      'when your note on the words "the App tab" in the rule is sent, '
      'then the server is asked to note it with the words, where they start in the rule.',
      () async {
        await backend.noteOnPage(
          const PageId(1),
          version: 2,
          path: '#rules > li:nth-child(3)',
          text: "Try it opens that option in the App tab, at the bar's state.",
          address: '#d-card',
          words: 'Does it keep its tab?',
          quoted: const QuotedWords(text: 'the App tab', start: 28),
        );

        expect(api.calls.single.last, ['words', 'the App tab', 28]);
      },
    );

    test('when your note is sent under its send id, '
        'then the server is asked to note it under that id (S491).', () async {
      await backend.noteOnPage(
        const PageId(1),
        version: 2,
        path: '#rules > li:nth-child(3)',
        text: "Try it opens that option in the App tab, at the bar's state.",
        address: '#d-card',
        words: 'Could Try it open an overlay instead?',
        sendId: 'w1-4',
      );

      expect(api.calls.single.last, 'sendId: w1-4');
    });

    test('when your note is sent at no state, '
        'then the server is asked to note it with no address.', () async {
      await backend.noteOnPage(
        const PageId(1),
        version: 2,
        path: '#rules > li:nth-child(3)',
        text: "Try it opens that option in the App tab, at the bar's state.",
        address: '',
        words: 'Could Try it open an overlay instead?',
      );

      expect(api.calls.single[5], isNull);
    });

    test('when your note is sent, '
        "then its entry is the server's note n3, on itself.", () async {
      final entry = await backend.noteOnPage(
        const PageId(1),
        version: 2,
        path: '#rules > li:nth-child(3)',
        text: "Try it opens that option in the App tab, at the bar's state.",
        address: '#d-card',
        words: 'Could Try it open an overlay instead?',
      );

      expect(
        (entry.kind, entry.id, entry.note),
        (PageEntryKind.note, 'n3', 'n3'),
      );
    });

    test(
      'when your note on the words "the App tab" in the rule is sent, '
      "then its entry is on the words, as the server's note keeps them.",
      () async {
        final entry = await backend.noteOnPage(
          const PageId(1),
          version: 2,
          path: '#rules > li:nth-child(3)',
          text: "Try it opens that option in the App tab, at the bar's state.",
          address: '#d-card',
          words: 'Does it keep its tab?',
          quoted: const QuotedWords(text: 'the App tab', start: 28),
        );

        expect(entry.quoted, const QuotedWords(text: 'the App tab', start: 28));
      },
    );

    group('when your words in n1 are sent under their send id,', () {
      late PageEntry entry;

      setUp(
        () async => entry = await backend.writeInPageNote(
          const PageId(1),
          'n1',
          'And on the phone?',
          sendId: 'w1-4',
        ),
      );

      test(
        'then the server is asked to write them in n1 under that id (S491).',
        () {
          expect(api.calls, [
            ['writePage', 1, 'n1', 'And on the phone?', 'sendId: w1-4'],
          ]);
        },
      );

      test('then the entry they made carries that id (A338).', () {
        expect(entry.sendId, 'w1-4');
      });
    });

    test('when your words in n1 are sent, '
        'then the server is asked to write them in n1.', () async {
      await backend.writeInPageNote(const PageId(1), 'n1', 'And on the phone?');

      expect(api.calls, [
        ['writePage', 1, 'n1', 'And on the phone?'],
      ]);
    });

    test(
      'when your words in n1 are sent with a screenshot, '
      'then the server is asked to write them in n1 with the screenshot, by its name and bytes.',
      () async {
        final screen = searchScreen();

        await backend.writeInPageNote(
          const PageId(1),
          'n1',
          'And on the phone? [image 1]',
          images: [YourImage(name: 'search-today.png', bytes: screen)],
        );

        expect(api.calls, [
          [
            'writePage',
            1,
            'n1',
            'And on the phone? [image 1]',
            [
              ['search-today.png', screen],
            ],
          ],
        ]);
      },
    );

    test(
      'when your note on the rule is sent with a screenshot, '
      'then the server is asked to note it with the screenshot, by its name and bytes.',
      () async {
        final screen = searchScreen();

        await backend.noteOnPage(
          const PageId(1),
          version: 2,
          path: '#rules > li:nth-child(3)',
          text: "Try it opens that option in the App tab, at the bar's state.",
          address: '#d-card',
          words: 'Like this? [image 1]',
          images: [YourImage(name: 'search-today.png', bytes: screen)],
        );

        expect(api.calls, [
          [
            'notePage',
            1,
            2,
            '#rules > li:nth-child(3)',
            "Try it opens that option in the App tab, at the bar's state.",
            '#d-card',
            'Like this? [image 1]',
            [
              ['search-today.png', screen],
            ],
          ],
        ]);
      },
    );

    test(
      'when your edit of n4 is kept with a screenshot, '
      'then the server is asked to edit n4 with the screenshot, by its name and bytes.',
      () async {
        final screen = searchScreen();

        await backend.editPageNote(
          const PageId(1),
          'n4',
          'It could, as here: [image 1]',
          images: [YourImage(name: 'search-today.png', bytes: screen)],
        );

        expect(api.calls, [
          [
            'editPageNote',
            1,
            'n4',
            'It could, as here: [image 1]',
            [
              ['search-today.png', screen],
            ],
          ],
        ]);
      },
    );

    test('when your words in n1 are sent, '
        'then their entry is a write in n1, with your words.', () async {
      final entry = await backend.writeInPageNote(
        const PageId(1),
        'n1',
        'And on the phone?',
      );

      expect(
        (entry.kind, entry.note, entry.words),
        (PageEntryKind.write, 'n1', 'And on the phone?'),
      );
    });

    test('when Seen is pressed on v2, '
        'then the server is told you saw v2.', () async {
      await backend.seeAgentPage(const PageId(1), version: 2);

      expect(api.calls, [
        ['seenPage', 1, 2],
      ]);
    });

    test("when n1's card shows whole, "
        "then the server is told to read n1's replies.", () async {
      await backend.readPageNote(const PageId(1), 'n1');

      expect(api.calls, [
        ['readPage', 1, 'n1'],
      ]);
    });
  });

  group('Given the server refusing notes on the decisions page,', () {
    late FakeApi api;
    late Backend backend;

    setUp(() {
      api = FakeApi()
        ..pageRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.notFound,
          message: 'decisions-page has no v4',
        );
      backend = backendOver(api);
    });

    test('when your note is sent, '
        "then it is refused, with the server's reason.", () async {
      final refused = await backend
          .noteOnPage(
            const PageId(1),
            version: 4,
            path: '#rules > li:nth-child(3)',
            text:
                "Try it opens that option in the App tab, at the bar's state.",
            address: '#d-card',
            words: 'Could Try it open an overlay instead?',
          )
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(
        refused,
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'Decisions-page has no v4.',
        ),
      );
    });

    test('when your words in n1 are sent, '
        "then they are refused, with the server's reason.", () async {
      final refused = await backend
          .writeInPageNote(const PageId(1), 'n1', 'And on the phone?')
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(
        refused,
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'Decisions-page has no v4.',
        ),
      );
    });
  });
}
