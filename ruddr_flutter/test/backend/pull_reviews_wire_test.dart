import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/picture.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

// A PR's review on the wire (S567; A392): opened from its row with no chat
// holding it, its ask kept, given to a chat or a new reviewer, given back,
// and its notes' images read by its page.

/// harbor's id on the server.
const harbor = 3;

/// PR #5602's review's page.
const review = 40;

/// PR #5602's review as the server tells it, held by chat [chatId], 0 for
/// none, the line after your notes on it [notesLine], none told unless given.
wire.Page reviewRow({int chatId = 0, String? notesLine}) => wire.Page(
  id: review,
  projectId: harbor,
  topic: 'pr-harbor-dev-harbor-5602',
  chatId: chatId,
  file: '',
  folder: 'pages/3/pr-harbor-dev-harbor-5602',
  latestVersion: 0,
  openedAt: DateTime.utc(2026, 12, 20, 19),
  heldSince: DateTime.utc(2026, 12, 20, 19),
  kind: wire.PageKind.review,
  notesLine: notesLine,
);

void main() {
  group(
    "Given the server opening harbor's PR #5602's review with no chat holding it,",
    () {
      late FakeApi api;

      setUp(() => api = FakeApi()..pullPage = reviewRow());

      test(
        "when the app opens PR #5602's review, "
        'then the server is asked for it in harbor, and the app has it as no chat\'s.',
        () async {
          final page = await backendOver(
            api,
          ).openPull(const ProjectId(harbor), 5602);

          expect(
            {'call': api.calls.last, 'id': page.id, 'chat': page.chat},
            {
              'call': ['openPull', harbor, 5602],
              'id': const PageId(review),
              'chat': null,
            },
          );
        },
      );

      test(
        'when the ask Read the tide parser. is kept on it, '
        'then the server is asked to keep it on PR #5602\'s review.',
        () async {
          await backendOver(
            api,
          ).setReviewAsk(const PageId(review), 'Read the tide parser.');

          expect(api.calls.last, [
            'setReviewAsk',
            review,
            'Read the tide parser.',
          ]);
        },
      );

      test(
        'when Fix what each note says. is kept after your notes on it, '
        "then the server is asked to keep it on PR #5602's review (A675).",
        () async {
          await backendOver(
            api,
          ).setNotesLine(const PageId(review), 'Fix what each note says.');

          expect(api.calls.last, [
            'setNotesLine',
            review,
            'Fix what each note says.',
          ]);
        },
      );

      test(
        "when the app opens PR #5602's review, the server telling no line after your notes, as an older one, "
        'then the app has none of it to change (A675).',
        () async {
          final page = await backendOver(
            api,
          ).openPull(const ProjectId(harbor), 5602);

          expect(page.notesLine, isNull);
        },
      );
    },
  );

  test(
    "Given the server keeping no line after your notes on PR #5602's review, as you emptied it, "
    'when the app opens the review, '
    'then the app has it empty (A675).',
    () async {
      final api = FakeApi()..pullPage = reviewRow(notesLine: '');

      final page = await backendOver(
        api,
      ).openPull(const ProjectId(harbor), 5602);

      expect(page.notesLine, '');
    },
  );

  test(
    "Given the server giving PR #5602's review to Docs pass, "
    'when the app gives it with the ask Read the tide parser., '
    'then the server is asked to, and the app has it as Docs pass\'s.',
    () async {
      final api = FakeApi()..pullPage = reviewRow(chatId: 72);

      final page = await backendOver(api).giveReview(
        const PageId(review),
        const ChatId(72),
        'Read the tide parser.',
      );

      expect(
        {'call': api.calls.last, 'chat': page.chat},
        {
          'call': ['giveReview', review, 72, 'Read the tide parser.'],
          'chat': const ChatId(72),
        },
      );
    },
  );

  test(
    "Given the server giving PR #5602's review to Docs pass, "
    'when the app gives it with an ask about one of its checks, '
    "then the server is asked to, and to leave the review's own ask as it was (S698).",
    () async {
      final api = FakeApi()..pullPage = reviewRow(chatId: 72);

      await backendOver(api).giveReview(
        const PageId(review),
        const ChatId(72),
        'App tests failed on #5602: find why.',
        keepAsk: false,
      );

      expect(api.calls.last, [
        'giveReview',
        review,
        72,
        'App tests failed on #5602: find why.',
        'its own ask kept',
      ]);
    },
  );

  test(
    "Given the server starting a reviewer for PR #5602's review, "
    'when the app starts one on Claude in the reviewer role, on Opus 5.5 at high, '
    'then the server is asked to, with the ask as the box has it, and the app has its new chat.',
    () async {
      final api = FakeApi();

      final chat = await backendOver(api).startReviewer(
        const PageId(review),
        kind: AgentKind.claude,
        ask: 'Read the tide parser.',
        seed: 'ab90',
        role: 'reviewer',
        model: 'opus-5.5',
        effort: 'high',
      );

      expect(
        {'call': api.calls.last, 'chat': chat},
        {
          'call': [
            'startReviewer',
            review,
            wire.AgentKind.claude,
            'Read the tide parser.',
            'ab90',
            'reviewer',
            'opus-5.5',
            'high',
          ],
          'chat': const ChatId(9),
        },
      );
    },
  );

  test(
    "Given the server starting a reviewer for PR #5602's review, "
    'when the app starts one with an ask about one of its checks, '
    "then the server is asked to, and to leave the review's own ask as it was (S698).",
    () async {
      final api = FakeApi();

      await backendOver(api).startReviewer(
        const PageId(review),
        kind: AgentKind.claude,
        ask: 'App tests failed on #5602: find why.',
        seed: 'ab90',
        keepAsk: false,
      );

      expect(api.calls.last, [
        'startReviewer',
        review,
        wire.AgentKind.claude,
        'App tests failed on #5602: find why.',
        'ab90',
        null,
        null,
        null,
        'its own ask kept',
      ]);
    },
  );

  test(
    "Given the server giving PR #5602's review back to you, "
    'when the app takes it back, '
    'then the server is asked to, and the app has it as no chat\'s.',
    () async {
      final api = FakeApi()..pullPage = reviewRow();

      final page = await backendOver(api).takeReviewBack(const PageId(review));

      expect(
        {'call': api.calls.last, 'chat': page.chat},
        {
          'call': ['takeReviewBack', review],
          'chat': null,
        },
      );
    },
  );

  test(
    "Given the server keeping image shot-1.png of a note on PR #5602's review, "
    'when the app reads it by the review, '
    'then it has its bytes.',
    () async {
      final api = FakeApi()
        ..pageImages[(review, 'shot-1.png')] = ByteData.sublistView(
          Uint8List.fromList([1, 2, 3]),
        );

      final read = await backendOver(
        api,
      ).readPicture('shot-1.png', const OnPage(PageId(review)));

      expect(read.bytes, [1, 2, 3]);
    },
  );
}
