import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/typed_images.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudeImagePrompt;

/// Which images a line of Claude's holds, and whose they are, is told by what
/// Ruddr typed, never by what reads as a placeholder in its words (S919):
/// `[Image #7]` in a note, a step or your own words is what somebody wrote.
void main() {
  final at = DateTime.utc(2026, 12, 28, 19);
  const step = 'unit S1 is yours · compare it with [Image #7]';

  /// Your ask of a review, your note there with dock.png, as Claude's line
  /// keeps it, its path gone.
  final ask = askNote(
    ChatImages.watchLineWith(
      'pr-harbor-11 note n1 on lib/dock.dart:1 · “Too long”',
      ['/scratch/dock.png'],
      1,
    ).split('\n').first,
  );

  /// dock.png, that ask's; and graph.png, with your "Look at the graph".
  final dock = TypedImages.of(ask, ids: ['dock.png'], yours: const []);
  final graph = TypedImages.of(
    'Look at the graph',
    ids: ['graph.png'],
    yours: const [0],
  );

  group(
    'Given a step of Ruddr\'s that quotes "[Image #7]", a review\'s ask with dock.png in its note, and your "Look at the graph" with graph.png, joined in Claude\'s box,',
    () {
      final recorded =
          '${typedNote([step])}[Image #1]$ask[Image #2]Look at the graph';

      test(
        'when Claude\'s line of them at rest is read by what Ruddr typed, '
        'then it draws "Look at the graph" as yours, with graph.png alone.',
        () {
          final line = const ClaudeAdapter()
              .parse(claudeImagePrompt('p1', recorded, at, images: 2))
              .imaged!;
          final known = LineImages.find(
            line.text,
            [dock, graph],
            count: line.images,
          )!.images;
          final read = ClaudeAdapter.imagedAs(line, known) as ItemEntry;

          expect(
            [
              read.item.kind,
              read.images?.words,
              read.images?.ownOf(known.ids).join(' '),
            ],
            [ChatItemKind.userText, 'Look at the graph', 'graph.png'],
          );
        },
      );

      test(
        'when Claude\'s enqueue of them is read by what Ruddr typed, '
        'then your queued words are "Look at the graph", with graph.png alone.',
        () {
          final enqueued =
              const ClaudeAdapter().parse(claudeEnqueue(recorded, at))
                  as Enqueued;
          final known = LineImages.find(enqueued.text, [dock, graph])!.images;
          final read = ClaudeAdapter.enqueuedAs(enqueued, known);

          expect(
            [read.yourWords, read.images?.join(' ')],
            ['Look at the graph', 'graph.png'],
          );
        },
      );
    },
  );

  test(
    'Given that Ruddr typed "Look at the graph" with graph.png, '
    'when a line holds "Look at the dock" with an image, typed into the terminal, '
    'then it finds none.',
    () {
      final found = LineImages.find('[Image #1]Look at the dock', [
        graph,
      ], count: 1);

      expect(found, isNull);
    },
  );

  test(
    'Given that Ruddr typed "Look at the graph" with graph.png, '
    'when a line holds it with an image of the terminal\'s joined after it, '
    'then it finds none, as it can\'t tell which is which.',
    () {
      final found = LineImages.find(
        '[Image #1]Look at the graph[Image #2]and this',
        [graph],
        count: 2,
      );

      expect(found, isNull);
    },
  );

  test(
    'Given that Ruddr typed "Look" with look.png, then "Look at the graph" with graph.png, '
    'when a line holds "Look at the graph" with an image, '
    'then that image is graph.png.',
    () {
      final look = TypedImages.of('Look', ids: ['look.png'], yours: const [0]);

      final found = LineImages.find('[Image #1]Look at the graph', [
        look,
        graph,
      ], count: 1);

      expect(found?.images.ids.join(' '), 'graph.png');
    },
  );

  test(
    'Given that Ruddr typed "Compare it with [Image #2] from yesterday." with first.png, '
    'when its line\'s words are read, '
    'then they keep "[Image #2]", as you wrote it.',
    () {
      const words = 'Compare it with [Image #2] from yesterday.';
      const recorded = '[Image #1]$words';
      final typed = TypedImages.of(
        words,
        ids: ['first.png'],
        yours: const [0],
      );

      final read = LineImages.find(
        recorded,
        [typed],
        count: 1,
      )?.images.wordsIn(recorded);

      expect(read, words);
    },
  );
}
