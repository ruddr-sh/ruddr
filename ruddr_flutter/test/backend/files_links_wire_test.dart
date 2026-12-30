import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

// Where a link in a worktree's Markdown file leads, on the wire (A731).

const _kestrel = '/home/you/code/kestrel';

void main() {
  group(
    "Given the server knows that ./models.md#sizes in kestrel's docs/guide.md leads to docs/models.md, at its heading sizes,",
    () {
      late FakeApi api;

      setUp(
        () => api = FakeApi()
          ..filesLinks[(3, _kestrel, 'docs/guide.md', './models.md#sizes')] =
              wire.FilesLinked(path: 'docs/models.md', heading: 'sizes'),
      );

      test(
        'when the app asks where it leads, '
        'then the server is asked it as the file has it, and the file and its heading come.',
        () async {
          final linked = await backendOver(api).filesLinked(
            const ProjectId(3),
            _kestrel,
            'docs/guide.md',
            './models.md#sizes',
          );

          expect(
            (
              asked: [
                for (final call in api.calls)
                  if (call.first == 'filesLinked') call.sublist(1).join(' '),
              ].join(' / '),
              linked: linked,
            ),
            (
              asked: '3 $_kestrel docs/guide.md ./models.md#sizes',
              linked: (path: 'docs/models.md', heading: 'sizes'),
            ),
          );
        },
      );

      test('when the app asks where ./gone.md in it leads, '
          'then nothing comes.', () async {
        final linked = await backendOver(api).filesLinked(
          const ProjectId(3),
          _kestrel,
          'docs/guide.md',
          './gone.md',
        );

        expect(linked, isNull);
      });
    },
  );
}
