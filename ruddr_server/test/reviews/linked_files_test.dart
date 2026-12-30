import 'dart:convert';
import 'dart:typed_data';

import 'package:ruddr_server/src/reviews/blob_text.dart';
import 'package:ruddr_server/src/reviews/linked_files.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

/// What a review's Markdown costs git to follow (S946): a link of git's is read no
/// further than a path may be long, and a site's pages are read for a link alone,
/// once a commit. `review_links_test` holds where each address leads.
void main() {
  test(
    'Given git\'s link docs/chart, whose text is of 50 MB, '
    'when the picture chart is asked, '
    'then it leads nowhere, and no more of that text was asked for than a path may be long.',
    () async {
      final git = _Git({'link': 'a' * 100}, sizes: {'link': 50 << 20});
      final files = LinkedFiles((
        blobs: {'docs/guide.md': 'guide', 'docs/chart': 'link'},
        links: {'docs/chart'},
      ), git);

      final path = await files.pictureOf('chart', from: 'docs/guide.md');

      expect(
        [path, git.asked],
        [
          null,
          ['link, 4096 bytes at most'],
        ],
      );
    },
  );

  group(
    'Given a page of a Docusaurus site whose 02-models.md has the slug /of-boats,',
    () {
      late _Git git;
      late LinkedFiles files;

      setUp(() {
        git = _Git({
          'settings': 'module.exports = {};\n',
          'models': '---\nslug: /of-boats\n---\n',
          'guide': '# Guide\n',
        });
        files = LinkedFiles((
          blobs: {
            'docusaurus.config.js': 'settings',
            'static/img/pier.png': 'pier',
            'docs/guide.md': 'guide',
            'docs/02-models.md': 'models',
          },
          links: {},
        ), git);
      });

      test(
        'when its picture /img/pier.png is asked, '
        'then it\'s found with nothing read.',
        () async {
          final path = await files.pictureOf(
            '/img/pier.png',
            from: 'docs/guide.md',
          );

          expect([path, git.asked], ['static/img/pier.png', isEmpty]);
        },
      );

      test(
        'when two links to /docs/of-boats are followed at once, then a third, '
        'then each leads to the page, and the settings and the slugs were read once.',
        () async {
          Future<String?> led() async => (await files.linkOf(
            '/docs/of-boats',
            from: 'docs/guide.md',
          ))?.path;

          final paths = [
            ...await Future.wait([led(), led()]),
            await led(),
          ];

          expect(
            [paths, git.asked],
            [
              ['docs/02-models.md', 'docs/02-models.md', 'docs/02-models.md'],
              ['text of settings', 'slugs of 2 pages', 'text of models'],
            ],
          );
        },
      );

      test(
        'when git can\'t read the settings as a link is followed, and can as it\'s followed again, '
        'then the second leads to the page.',
        () async {
          git.fails = true;
          final failed = await files
              .linkOf('/docs/of-boats', from: 'docs/guide.md')
              .then<Object?>((led) => led, onError: (Object error) => error);
          git.fails = false;

          final led = await files.linkOf(
            '/docs/of-boats',
            from: 'docs/guide.md',
          );

          expect(failed, isA<ReviewGitException>());
          expect(led?.path, 'docs/02-models.md');
        },
      );
    },
  );
}

/// A commit's git that holds [_texts] by their blobs, each of as many bytes as
/// [_sizes] says, else as it has, and keeps what it's [asked].
final class _Git implements CommitReads {
  _Git(this._texts, {this._sizes = const {}});

  final Map<String, String> _texts;
  final Map<String, int> _sizes;

  final asked = <String>[];

  var fails = false;

  @override
  Future<BlobBytes?> bytes(String blob, {required int most}) async {
    asked.add('$blob, $most bytes at most');
    final bytes = Uint8List.fromList(utf8.encode(_texts[blob]!));
    final size = _sizes[blob] ?? bytes.length;
    return (size: size, bytes: size > most ? null : bytes);
  }

  @override
  Future<Map<String, BlobText>> texts(List<String> blobs) async {
    if (fails) throw const ReviewGitException('git cat-file: killed');
    asked.addAll([for (final blob in blobs) 'text of $blob']);
    return {for (final blob in blobs) blob: BlobText(_texts[blob]!)};
  }

  @override
  Future<Set<String>> headed(
    List<String> paths, {
    required String pattern,
    required int within,
  }) async {
    asked.add('slugs of ${paths.length} pages');
    return {'docs/02-models.md'};
  }
}
