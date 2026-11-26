import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/page_kit.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/page_fixtures.dart';

void main() {
  group('Given the fake server with the page at v1 and no notes,', () {
    late FakeBackend backend;

    setUp(() => backend = PagesPage.backend());

    Future<PageEntry> noteOnTheRule(String words) => backend.noteOnPage(
      PagesPage.id,
      version: 1,
      path: PagesPage.rulePath,
      text: PagesPage.ruleText,
      address: '#d-card',
      words: words,
    );

    test('when two notes are taken, '
        'then they are numbered n1 and n2.', () async {
      final first = await noteOnTheRule('Too hard?');
      final second = await noteOnTheRule('And the phone?');

      expect((first.note, second.note), ('n1', 'n2'));
    });

    test('when a note, your words in it and a second note are taken, '
        'then the second note is n3, numbered after your words.', () async {
      final first = await noteOnTheRule('Too hard?');
      await backend.writeInPageNote(PagesPage.id, first.note!, 'Add it');
      final second = await noteOnTheRule('And the phone?');

      expect(second.note, 'n3');
    });

    test(
      "when a note is taken, then the page's chat gains its line.",
      () async {
        await noteOnTheRule('Too hard?');

        final thread = await backend.page(PagesPage.chat.id);
        expect(
          thread.items.whereType<PageLine>().single.entry.words,
          'Too hard?',
        );
      },
    );

    test('when a note is taken, '
        "then the page's view holds it in its thread.", () async {
      await noteOnTheRule('Too hard?');

      expect(backend.pageViewOf(PagesPage.id)?.notes.single.words, 'Too hard?');
    });

    test('when v2 is published, '
        "then the page's row says v2 is its latest.", () async {
      backend.publishPage(PagesPage.id, PagesPage.v2);

      expect(backend.agentPages.single.latestVersion, 2);
    });

    test('when a file v1 never kept is asked for, '
        'then it is refused.', () async {
      await expectLater(
        backend.agentPageFile(PagesPage.id, 1, 'app.css'),
        throwsA(isA<Refused>()),
      );
    });
  });

  test(
    'Given the fake server, '
    'when the kit is asked for, '
    'then it is the kit the server ships, so pages draw in it (S208).',
    () async {
      final kit = await PagesPage.backend().pageKit();

      expect(kit, kitStyle);
    },
  );

  test('Given the fake server with the page seen at v2, '
      'when the window says you saw v1, '
      'then the newest you saw stays v2.', () async {
    final backend = PagesPage.backend(
      row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
    );

    await backend.seeAgentPage(PagesPage.id, version: 1);

    expect(backend.agentPages.single.seenVersion, 2);
  });

  test("Given the fake server with a reply on the page you haven't seen, "
      'when the window says you saw the page, '
      'then the mark is cleared.', () async {
    final backend = PagesPage.backend(
      row: PagesPage.page.copyWith(replyUnseen: true),
    );

    await backend.seeAgentPage(PagesPage.id);

    expect(backend.agentPages.single.replyUnseen, isFalse);
  });

  group(
    "Given the fake server with n1's reply on the page one you haven't read,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend(
          view: AgentPageView(
            page: PagesPage.id,
            version: 1,
            file: PagesPage.file,
            thread: PagesPage.v1Talked.thread,
            unread: const {'n1'},
          ),
        );
      });

      test('when the window reads n1, '
          "then the page's thread gains your read up to its reply.", () async {
        await backend.readPageNote(PagesPage.id, 'n1');

        final read = backend.pageViewOf(PagesPage.id)!.thread.last;
        expect(
          (read.kind, read.note, read.upTo),
          (PageEntryKind.read, 'n1', 2),
        );
      });

      test('when the window reads n1, then n1 is no longer marked.', () async {
        await backend.readPageNote(PagesPage.id, 'n1');

        expect(backend.pageViewOf(PagesPage.id)!.unread, isEmpty);
      });
    },
  );

  group('Given the fake server with your note n1 and no reply in it,', () {
    group('when its agent replies in n1,', () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend(view: PagesPage.v1)
          ..replyInPageNote(PagesPage.id, 'n1', 'An overlay, yes.');
      });

      test('then n1 is marked.', () {
        expect(backend.pageViewOf(PagesPage.id)!.unread, {'n1'});
      });

      test("then the page's row marks a reply unseen.", () {
        expect(backend.agentPages.single.replyUnseen, isTrue);
      });
    });
  });
}
