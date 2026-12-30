import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import 'note_images_client_test.dart' show RecordingClient, backendOver;

// A review's follow and your open reach the server's endpoints as A199 has
// them: through the backend, the app's API and the server's generated
// client, `reviews.get` with `tellsOpened` true, so following it isn't your
// open, with `readsMoves` true, so its state is told by what moved (A462),
// with `readsViewMoves` true, so a new head is too (A475), with `readsSteps`
// true, so it says how far its code came (A662), and `reviews.opened` once its
// pane shows to you, with `reviews.seenGitHub` for GitHub's comments in it
// (A763). The server's own tests go on from there
// (ruddr_server/test/reviews/review_opened_test.dart, github_seen_test.dart).

void main() {
  test(
    "Given the server's generated client, its calls recorded, "
    'when the app follows review 42, '
    'then reviews.get is called for it with tellsOpened, readsMoves, readsViewMoves and readsSteps true.',
    () async {
      final client = RecordingClient(Object());

      final following = backendOver(
        client,
      ).watchReview(const PageId(42)).listen((_) {});
      addTearDown(following.cancel);
      await pumpEventQueue();

      final [call] = client.streamed;
      expect((call.endpoint, call.method), ('reviews', 'get'));
      expect(call.args, {
        'pageId': 42,
        'tellsOpened': true,
        'readsMoves': true,
        'readsViewMoves': true,
        'readsSteps': true,
      });
    },
  );

  test("Given the server's generated client, its calls recorded, "
      'when review 42 shows to you, '
      'then reviews.opened is called for it.', () async {
    final client = RecordingClient(Object());

    await backendOver(client).openedReview(const PageId(42));

    final [call] = client.taken;
    expect((call.endpoint, call.method), ('reviews', 'opened'));
    expect(call.args, {'pageId': 42});
  });

  test("Given the server's generated client, its calls recorded, "
      "when you've seen review 42's comments on GitHub up to one of 11:00, "
      'then reviews.seenGitHub is called for it with that time.', () async {
    final client = RecordingClient(Object());
    final upTo = DateTime.utc(2026, 12, 29, 11);

    await backendOver(client).seenReviewGitHub(const PageId(42), upTo);

    final [call] = client.taken;
    expect((call.endpoint, call.method), ('reviews', 'seenGitHub'));
    expect(call.args, {'pageId': 42, 'upTo': upTo});
  });
}
