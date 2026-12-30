import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/fake_api.dart';
import 'reviews_wire_test.dart' show first, reviewPage;
import 'server_backend_test.dart' show backendOver;

// A picture of a review's Markdown page, on the wire (S946; A706).

void main() {
  group(
    'Given the server has the picture img/pier.png of docs/backups.md, of three bytes,',
    () {
      late FakeApi api;

      setUp(
        () => api = FakeApi()
          ..reviewPictures[(
            reviewPage,
            'docs/backups.md',
            'img/pier.png',
          )] = wire.ReviewPicture(
            path: 'docs/img/pier.png',
            blob: 'b1',
            type: 'image/png',
            size: 3,
            bytes: ByteData.sublistView(Uint8List.fromList([7, 8, 9])),
          ),
      );

      test(
        'when the app asks for it at the first commit, holding the blob b0, '
        'then the server is asked it so, and its file, its blob, its type, its size and its bytes come.',
        () async {
          final picture = await backendOver(api).reviewPicture(
            const PageId(reviewPage),
            'docs/backups.md',
            first,
            'img/pier.png',
            has: 'b0',
          );

          expect(
            (
              asked: [
                for (final call in api.calls)
                  if (call.first == 'reviewPicture') call.sublist(1).join(' '),
              ].join(' / '),
              file: '${picture?.path} ${picture?.blob} ${picture?.type}',
              holds: '${picture?.size}: ${picture?.bytes?.join(' ')}',
            ),
            (
              asked: '$reviewPage docs/backups.md $first img/pier.png b0',
              file: 'docs/img/pier.png b1 image/png',
              holds: '3: 7 8 9',
            ),
          );
        },
      );

      test('when the app asks for img/gone.png of it, '
          'then nothing comes.', () async {
        final picture = await backendOver(api).reviewPicture(
          const PageId(reviewPage),
          'docs/backups.md',
          first,
          'img/gone.png',
        );

        expect(picture, isNull);
      });
    },
  );
}
