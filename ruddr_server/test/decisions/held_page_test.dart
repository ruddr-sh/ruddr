import 'dart:math';

import 'package:ruddr_server/src/decisions/held_page.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../projects/support/kept_list.dart' show pageAfter, pageCounts;

/// What an app is sent of a page before it's opened (S1007): of its thread,
/// the entries its card and its lists read, then what moves of those, so that
/// they count what they'd count with the thread whole. The page and what is
/// written on it are made up.
void main() {
  /// When all of it is written.
  final at = DateTime.utc(2026, 12, 30, 9);

  /// Page design of a chat, at v1, its notes going together, your words sent
  /// up to number [sentUpTo] and given to its agent up to [watchedUpTo]; a
  /// review with [review].
  Page design({int sentUpTo = 0, int watchedUpTo = 0, bool review = false}) =>
      Page(
        id: 7,
        projectId: 1,
        topic: 'design',
        chatId: 1,
        kind: review ? PageKind.review : PageKind.file,
        file: review ? '' : 'design/index.html',
        folder: 'pages/1/design',
        latestVersion: review ? 0 : 1,
        openedAt: at,
        heldSince: at,
        notes: PageNotes.together,
        sentUpTo: sentUpTo,
        watchedUpTo: watchedUpTo,
      );

  /// A line of a thread, as the app gets it.
  PageEntry entryOf(Map<String, Object?> line) => PageEntry(
    kind: PageEntryKind.fromJson(line['kind']! as String),
    at: at,
    id: line['id'] as String?,
    note: line['note'] as String?,
    deletes: line['deletes'] as String?,
    edits: line['edits'] as String?,
    version: line['version'] as int?,
    text: line['text'] as String?,
    answers: (line['answers'] as List<Object?>?)?.cast(),
    upTo: line['upTo'] as int?,
  );

  /// Page [row] as the server holds it, its thread [lines] (mechanics only).
  HeldPage held(Page row, List<Map<String, Object?>> lines) => HeldPage(
    page: row,
    lines: lines,
    questions: const [],
    counted: const [],
    review: null,
    entryOf: entryOf,
    whole: () => ChatPageState(
      page: row,
      thread: [for (final line in lines) entryOf(line)],
      unread: const [],
      questions: const [],
    ),
  );

  /// [entries], each as its kind and the note it's in, or its own id.
  List<String> kindsOf(Iterable<PageEntry> entries) => [
    for (final entry in entries)
      '${entry.kind.name} ${entry.note ?? entry.id ?? entry.deletes}',
  ];

  group(
    'Given a page whose note n1 its agent resolved, whose note n3 its agent answered, and whose v2 answered neither,',
    () {
      final lines = [
        {'kind': 'note', 'id': 'n1', 'text': 'Fewer?'},
        {'kind': 'reply', 'id': 'n2', 'note': 'n1', 'text': 'Fewer now.'},
        {'kind': 'resolve', 'note': 'n1', 'upTo': 1},
        {'kind': 'note', 'id': 'n3', 'text': 'Wider?'},
        {'kind': 'read', 'note': 'n1', 'upTo': 2},
        {'kind': 'reply', 'id': 'n4', 'note': 'n3', 'text': 'Why?'},
        {'kind': 'version', 'version': 2, 'answers': <String>[]},
      ];
      final row = design(sentUpTo: 3, watchedUpTo: 3);

      test(
        'when an app is sent its card, '
        'then it holds n3\'s thread, none of its words, and v2.',
        () {
          final card = held(row, lines).card;

          expect(
            {
              'thread': kindsOf(card.thread),
              'words': card.thread.map((entry) => entry.text).toSet(),
            },
            {
              'thread': ['note n3', 'reply n3', 'version null'],
              'words': {null},
            },
          );
        },
      );

      test(
        'when you write in n1 again, '
        'then an app that holds the card is sent it anew, n1\'s thread whole.',
        () {
          final now = held(row, [
            ...lines,
            {'kind': 'write', 'id': 'n5', 'note': 'n1', 'text': 'Still.'},
          ]);

          final told = now.since(held(row, lines));

          expect(
            {
              'thread': kindsOf(told.card!.thread),
              'moved': told.move,
            },
            {
              'thread': [
                'note n1',
                'reply n1',
                'resolve n1',
                'note n3',
                'reply n3',
                'version null',
                'write n1',
              ],
              'moved': null,
            },
          );
        },
      );

      test(
        'when its agent replies in n1 once more, '
        'then an app that holds the card is told nothing.',
        () {
          final now = held(row, [
            ...lines,
            {'kind': 'reply', 'id': 'n5', 'note': 'n1', 'text': 'And then.'},
          ]);

          expect(now.since(held(row, lines)), (card: null, move: null));
        },
      );

      test(
        'when its agent resolves n3, '
        'then an app that holds the card is told the resolve alone.',
        () {
          final now = held(row, [
            ...lines,
            {'kind': 'resolve', 'note': 'n3', 'upTo': 3},
          ]);

          final told = now.since(held(row, lines));

          expect(
            [told.card, kindsOf(told.move!.entries!), told.move!.page],
            [
              null,
              ['resolve n3'],
              null,
            ],
          );
        },
      );
    },
  );

  test(
    'Given a page whose note n1 its agent resolved, and your write n2 there since, waiting to be sent, '
    'when you delete the write, '
    'then an app that holds the card counts nothing on it, as with its thread whole.',
    () {
      final row = design(sentUpTo: 1, watchedUpTo: 1);
      final before = held(row, [
        {'kind': 'note', 'id': 'n1', 'text': 'Fewer?'},
        {'kind': 'resolve', 'note': 'n1', 'upTo': 1},
        {'kind': 'write', 'id': 'n2', 'note': 'n1', 'text': 'Still.'},
      ]);
      final after = held(row, [
        ...before.lines,
        {'kind': 'delete', 'deletes': 'n2'},
      ]);

      final app = pageAfter(before.card, after.since(before).move!);

      expect(
        [pageCounts(before.card, []).toSend, pageCounts(app, [])],
        [1, pageCounts(after.whole!, [])],
      );
    },
  );

  test(
    'Given a page whose note n1 its agent answered and you resolved, '
    'when you open n1 again (S1006), '
    'then an app that holds the card is sent it anew, n1 counted as with its thread whole.',
    () {
      final row = design(sentUpTo: 1, watchedUpTo: 1);
      final before = held(row, [
        {'kind': 'note', 'id': 'n1', 'text': 'Fewer?'},
        {'kind': 'reply', 'id': 'n2', 'note': 'n1', 'text': 'Fewer now.'},
        {'kind': 'resolve', 'note': 'n1', 'upTo': 1},
      ]);
      final after = held(row, [
        ...before.lines,
        {'kind': 'reopen', 'note': 'n1'},
      ]);

      final app = after.since(before).card!;

      expect(
        [
          pageCounts(before.card, []).threads,
          pageCounts(app, []).threads,
          pageCounts(app, []),
        ],
        [0, 1, pageCounts(after.whole!, [])],
      );
    },
  );

  test(
    'Given a page whose note n1 its agent resolved, given to it and sent, '
    'when its agent leaves it and your words on it are owed to the next, '
    'then an app that holds the card is sent it anew, n1 counted as waiting to be sent.',
    () {
      final lines = [
        {'kind': 'note', 'id': 'n1', 'text': 'Fewer?'},
        {'kind': 'resolve', 'note': 'n1', 'upTo': 1},
      ];

      final told = held(
        design(),
        lines,
      ).since(held(design(sentUpTo: 1, watchedUpTo: 1), lines));

      expect(
        [kindsOf(told.card!.thread), pageCounts(told.card!, []).toSend],
        [
          ['note n1', 'resolve n1'],
          1,
        ],
      );
    },
  );

  group(
    'Given a team\'s review with 6,000 findings, each resolved, one open, and your note n6002, waiting to be sent,',
    () {
      final lines = [
        for (var n = 1; n <= 6000; n++) ...[
          {'kind': 'finding', 'id': 'n$n', 'text': 'Line $n drifts.'},
          {'kind': 'resolve', 'note': 'n$n', 'upTo': 0},
        ],
        {'kind': 'finding', 'id': 'n6001', 'text': 'It reads twice.'},
        {'kind': 'note', 'id': 'n6002', 'text': 'Why here?'},
      ];
      final row = design(review: true);

      test('when an app is sent its card, then it holds your note alone.', () {
        expect(kindsOf(held(row, lines).card.thread), ['note n6002']);
      });

      test(
        'when its reviewer gives one more finding, '
        'then an app that holds the card is told nothing.',
        () {
          final now = held(row, [
            ...lines,
            {'kind': 'finding', 'id': 'n6003', 'text': 'And here.'},
          ]);

          expect(now.since(held(row, lines)), (card: null, move: null));
        },
      );
    },
  );

  test(
    'Given a page and two hundred series of what is written on it, each of sixty steps from a seed of its own, '
    'when an app that holds its card is told each step, or a few at once, '
    'then it counts what it would with the thread whole, each time.',
    () {
      for (var seed = 1; seed <= 200; seed++) {
        final random = Random(seed);
        final steps = <String>[];
        var lines = <Map<String, Object?>>[];
        var row = design();
        var number = 0;
        var told = held(row, lines);
        var app = told.card;
        String? oneOf(Iterable<String> all) =>
            all.isEmpty ? null : all.elementAt(random.nextInt(all.length));

        for (var step = 0; step < 60; step++) {
          final gone = {for (final line in lines) line['deletes']};
          final notes = [
            for (final line in lines)
              if (line case {
                'kind': 'note' || 'agentNote',
                'id': final String id,
              } when !gone.contains(id))
                id,
          ];
          // Of yours, not sent yet, nor deleted with their note.
          final waiting = [
            for (final line in lines)
              if (line case {'kind': 'note' || 'write', 'id': final String id})
                if (!gone.contains(id) &&
                    !gone.contains(line['note']) &&
                    int.parse(id.substring(1)) >
                        max(row.sentUpTo, row.watchedUpTo))
                  id,
          ];
          final note = oneOf(notes);
          final line = switch (random.nextInt(12)) {
            0 || 1 => {'kind': 'note', 'id': 'n${++number}', 'text': 'Note.'},
            2 => {'kind': 'agentNote', 'id': 'n${++number}', 'text': 'Look.'},
            3 when note != null => {
              'kind': 'write',
              'id': 'n${++number}',
              'note': note,
              'text': 'More.',
            },
            4 || 5 when note != null => {
              'kind': 'reply',
              'id': 'n${++number}',
              'note': note,
              'text': 'Done.',
            },
            6 when note != null => {
              'kind': 'resolve',
              'note': note,
              'upTo': random.nextBool() ? row.watchedUpTo : number,
            },
            7 => {
              'kind': 'version',
              'version': row.latestVersion + 1,
              'answers': [?note],
              'upTo': row.watchedUpTo,
            },
            8 when waiting.isNotEmpty => {
              'kind': 'delete',
              'deletes': oneOf(waiting),
            },
            9 => null,
            10 when note != null => {'kind': 'reopen', 'note': note},
            _ => {'kind': 'read', 'note': note, 'upTo': number},
          };
          if (line == null) {
            // Its notes sent, given, or, its agent undone, owed again.
            row = switch (random.nextInt(3)) {
              0 => row.copyWith(sentUpTo: number),
              1 => row.copyWith(sentUpTo: number, watchedUpTo: number),
              _ => row.copyWith(sentUpTo: 0, watchedUpTo: 0),
            };
            steps.add('sent ${row.sentUpTo}, given ${row.watchedUpTo}');
          } else {
            lines = [...lines, line];
            if (line['kind'] == 'version') {
              row = row.copyWith(latestVersion: row.latestVersion + 1);
            }
            steps.add('$line');
          }
          if (random.nextInt(3) == 0) continue;

          final now = held(row, lines);
          app = switch (now.since(told)) {
            (:final card?, move: _) => card,
            (card: _, :final move?) => pageAfter(app, move),
            _ => app,
          };
          told = now;
          expect(
            [pageCounts(app, []), app.page.latestVersion],
            [pageCounts(now.whole!, []), row.latestVersion],
            reason: 'seed $seed, after:\n${steps.join('\n')}',
          );
        }
      }
    },
  );
}
