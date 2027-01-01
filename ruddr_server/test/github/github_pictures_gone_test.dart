import 'package:ruddr_client/words_on_github.dart';
import 'package:ruddr_server/src/github/github_pictures.dart';
import 'package:test/test.dart';

import '../chats/support/pictures_kept.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/drawn_words.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// The pictures in words on GitHub go with the copy that holds those words (S1037;
/// github.md, *Issues*, *Reads and refresh*): an issue's as it closes, and a PR's.
/// GitHub is a fake signed in as sam, with made-up issues and PRs of harbor's.
void main() {
  withServerpod(
    'A picture in a closed issue\'s words',
    (sessionBuilder, _) {
      final opened = DateTime.utc(2026, 12, 9, 9);
      final closed = DateTime.utc(2026, 12, 10, 8);

      group(
        'Given harbor\'s open issue #6 and its open PR #11, each with a comment that holds a picture, both shown on a device,',
        () {
          late HarborPulls harbor;
          late GitHubPictures pictures;

          /// Harbor's issue #6, [state], last updated at [updated].
          void putSix({required String state, required DateTime updated}) =>
              harbor.putRepoIssue(
                issueShape(
                  repository: HarborPulls.repository,
                  number: 6,
                  title: 'Paint the hull',
                  state: state,
                  at: opened,
                  updated: updated,
                ),
              );

          /// Shows the picture of comment [id], on issue or PR [number].
          Future<KeptPicture> show(int number, int id) => pictures.read(
            GitHubWords.comment(HarborPulls.repository, number, id),
            'https://example.com/$id.png',
          );

          /// The issues and PRs that this computer keeps pictures of.
          Set<String> kept() => {
            for (final names in filesUnder(
              '${harbor.world.directory}/github-pictures',
            ))
              names.single.split('/').reversed.elementAt(1),
          };

          setUp(() async {
            harbor = await harborPulls(sessionBuilder);
            pictures = harbor.world.decisions.gitHubPictures!;
            putSix(state: 'open', updated: opened);
            await harbor.put([
              HarborPull(
                11,
                title: 'Moor the ferries',
                author: 'tove',
                association: 'CONTRIBUTOR',
                at: opened,
              ),
            ], updated: opened);
            for (final (number, id) in [(6, 601), (11, 1101)]) {
              harbor.github.put(
                '${HarborPulls.api}/issues/comments/$id',
                {
                  'id': id,
                  'body_html': drawnPicture(
                    harbor.github.putPicture(
                      '$id',
                      pngOf('picture $id', size: 400),
                    ),
                    said: 'https://example.com/$id.png',
                  ),
                },
                modified: opened,
              );
              await show(number, id);
            }
          });

          test(
            'when #6 closes on GitHub and its issues are read again, '
            'then its picture goes from this computer, and #11\'s stays.',
            () async {
              final events = await harbor.watchIssues();
              putSix(state: 'closed', updated: closed);
              await harbor.readIssuesAgain(events);

              expect(kept(), {'11'});
            },
          );

          test(
            'when #11 closes on GitHub and its PRs are read again, '
            'then its picture goes from this computer, and #6\'s stays.',
            () async {
              await harbor.readOnce();
              harbor.close(11, updated: closed);
              await harbor.readOnce();
              await until(
                () => kept().length == 1,
                what: 'one of the two pictures gone',
              );

              expect(kept(), {'6'});
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
