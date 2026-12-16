import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;

import '../support/fake_api.dart';
import 'review_language_wire_test.dart' show codeAt, tokensOf;
import 'review_texts_wire_test.dart' show baseBlob, headBlob;
import 'reviews_wire_test.dart' show first, picker, reviewPage;
import 'server_backend_test.dart' show backendOver;

// A commit's files on the wire (S410, S440; A296): History reads the texts
// of a commit's file by their blobs, its code, its blame and what its words
// are, at the commit, as it opens the file under its row.

void main() {
  group(
    "Given the server holding the picker's texts by their blobs, and its code as its language's server read it at the first commit,",
    () {
      late FakeApi api;

      setUp(
        () => api = FakeApi()
          ..reviewBlobs[(reviewPage, baseBlob)] = 'class Picker {}'
          ..reviewBlobs[(reviewPage, headBlob)] = 'class Picker {\n}'
          ..reviewCommitCodes[(reviewPage, first, picker)] = codeAt(
            first,
          ).code!,
      );

      test(
        "when History reads the picker's texts at the first commit by their blobs, "
        'then the server is asked for them at the first commit, and each comes by its blob.',
        () async {
          final backend = backendOver(api);

          final texts = await backend.reviewCommitTexts(
            const PageId(reviewPage),
            first,
            [baseBlob, headBlob],
          );

          expect(
            (
              asked: [
                for (final call in api.calls)
                  if (call.first == 'reviewTexts') call.sublist(1).join(' '),
              ].join(' / '),
              texts: [
                for (final MapEntry(:key, :value) in texts.entries)
                  '$key: $value',
              ].join(' / '),
            ),
            (
              asked: '$reviewPage [$baseBlob, $headBlob] $first',
              texts:
                  '$baseBlob: class Picker {} / '
                  '$headBlob: class Picker {\n}',
            ),
          );
        },
      );

      test(
        "when History reads the picker's code at the first commit, "
        "then the server is asked for it at the first commit, and line 11's tokens at its head come.",
        () async {
          final backend = backendOver(api);

          final code = await backend.reviewCommitCode(
            const PageId(reviewPage),
            first,
            picker,
          );

          expect(
            (
              asked: [
                for (final call in api.calls)
                  if (call.first == 'reviewCode') call.sublist(1).join(' '),
              ].join(' / '),
              head: tokensOf(code, CodeSide.head).join(' / '),
            ),
            (
              asked: '$reviewPage $picker $first',
              head: '11 keyword 4+6, type 11+9',
            ),
          );
        },
      );
    },
  );

  test(
    "Given the server blaming the picker at the first commit, its one line from the first commit, "
    "when History asks for the picker's blame at the first commit, "
    'then the server is asked for it at the first commit, and the blame comes at it.',
    () async {
      final api = FakeApi()
        ..reviewBlames[(reviewPage, picker)] = wire.ReviewBlame(
          path: picker,
          head: first,
          commits: [wire.ReviewBlameCommit(sha: first)],
          lines: [0],
        );
      final backend = backendOver(api);

      final blame = await backend.reviewBlame(
        const PageId(reviewPage),
        picker,
        commit: first,
      );

      expect(
        (
          asked: [
            for (final call in api.calls)
              if (call.first == 'reviewBlame') call.sublist(1).join(' '),
          ].join(' / '),
          head: blame?.head,
        ),
        (asked: '$reviewPage $picker $first', head: first),
      );
    },
  );

  test(
    "Given the server saying what line 11's ModelList is, "
    "when History asks what it is at the first commit, "
    'then the server is asked at the first commit, and what its language says comes as written.',
    () async {
      final api = FakeApi()
        ..reviewHovers[(reviewPage, picker, wire.ReviewSide.head, 11, 11)] =
            '```dart\nclass ModelList\n```';
      final backend = backendOver(api);

      final said = await backend.reviewHover(
        const PageId(reviewPage),
        picker,
        CodeSide.head,
        11,
        11,
        commit: first,
      );

      expect(
        (
          asked: [
            for (final call in api.calls)
              if (call.first == 'reviewHover') call.sublist(1).join(' '),
          ].join(' / '),
          said: said,
        ),
        (
          asked: '$reviewPage $picker head 11 11 $first',
          said: '```dart\nclass ModelList\n```',
        ),
      );
    },
  );
}
