import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/fake_api.dart';
import 'reviews_wire_test.dart' show first, reviewPage;
import 'server_backend_test.dart' show backendOver;

// Where a link on a review's Markdown page leads, on the wire (S946; A706).

void main() {
  group(
    'Given the server knows that ./restore.md#steps in docs/backups.md leads to docs/restore.md, at its heading steps,',
    () {
      late FakeApi api;

      setUp(
        () => api = FakeApi()
          ..reviewLinks[(
            reviewPage,
            'docs/backups.md',
            './restore.md#steps',
          )] = wire.ReviewLinked(
            path: 'docs/restore.md',
            heading: 'steps',
            text: '# Steps\n',
          ),
      );

      test(
        'when the app asks where it leads at the first commit, '
        'then the server is asked it so, and the file, its heading and its text there come.',
        () async {
          final linked = await backendOver(api).reviewLinked(
            const PageId(reviewPage),
            'docs/backups.md',
            first,
            './restore.md#steps',
          );

          expect(
            (
              asked: [
                for (final call in api.calls)
                  if (call.first == 'reviewLinked') call.sublist(1).join(' '),
              ].join(' / '),
              linked: linked,
            ),
            (
              asked: '$reviewPage docs/backups.md $first ./restore.md#steps',
              linked: (
                path: 'docs/restore.md',
                heading: 'steps',
                text: '# Steps\n',
              ),
            ),
          );
        },
      );

      test('when the app asks where ./gone.md in it leads, '
          'then nothing comes.', () async {
        final linked = await backendOver(api).reviewLinked(
          const PageId(reviewPage),
          'docs/backups.md',
          first,
          './gone.md',
        );

        expect(linked, isNull);
      });
    },
  );
}
