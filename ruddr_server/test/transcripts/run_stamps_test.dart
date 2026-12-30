import 'dart:math';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/page_lead.dart';
import 'package:test/test.dart';

/// A run's stamps (S238): each place in a run carries the run, by its first
/// line's id, and its place in it, counted from the agent's transcript
/// alone, in its order. Your message, Ruddr's resume prompt and the
/// transcript's compaction bound a run, and every other line the thread
/// draws is a place, the agent's words too; what Ruddr adds to a chat is
/// none of a run's, wherever it stands, as each line was marked when it
/// was made (S242). A page's run is read back from the transcript's items
/// before it, to the newest bound.
void main() {
  test(
    'Given your message, two calls with an output and the agent\'s words; another agent\'s mail, a call, its words, a second mail, a call and its words; a compaction, a third mail, a call and its words; the notice of your first call\'s job and the agent\'s words; a fourth mail, then Ruddr\'s resume, a call and the agent\'s words, '
    'when they are stamped from the chat\'s start, '
    'then the calls, the words, the mails and the notice up to the compaction are c1\'s run from 0, those after it to the resume the third mail\'s, and the resume begins its own; your message, the output and the compaction are in none.',
    () {
      final items = [
        _item(ChatItemKind.userText, 'p1', 0),
        _item(ChatItemKind.toolCall, 'c1', 1),
        _item(ChatItemKind.toolResult, 'o1', 2),
        _item(ChatItemKind.toolCall, 'c2', 3),
        _item(ChatItemKind.assistantText, 'w1', 4),
        _item(ChatItemKind.fromAgent, 'm1', 5),
        _item(ChatItemKind.toolCall, 'c3', 6),
        _item(ChatItemKind.assistantText, 'w2', 7),
        _item(ChatItemKind.fromAgent, 'm2', 8),
        _item(ChatItemKind.toolCall, 'c4', 9),
        _item(ChatItemKind.assistantText, 'w3', 10),
        _item(ChatItemKind.compaction, 'k1', 11),
        _item(ChatItemKind.fromAgent, 'm3', 12),
        _item(ChatItemKind.toolCall, 'c5', 13),
        _item(ChatItemKind.assistantText, 'w4', 14),
        _item(ChatItemKind.notice, 'n1', 15).copyWith(toolCallId: 'c1'),
        _item(ChatItemKind.assistantText, 'w5', 16),
        _item(ChatItemKind.fromAgent, 'm4', 17),
        _item(ChatItemKind.notice, 'z1', 18).copyWith(ruddrResume: true),
        _item(ChatItemKind.toolCall, 'c6', 19),
        _item(ChatItemKind.assistantText, 'w6', 20),
      ];

      final stamped = RunStamper(noRun).stampAll(items);

      expect(
        [for (final item in stamped) (item.id, item.runId, item.runAt)],
        [
          ('p1', null, null),
          ('c1', 'c1', 0),
          ('o1', null, null),
          ('c2', 'c1', 1),
          ('w1', 'c1', 2),
          ('m1', 'c1', 3),
          ('c3', 'c1', 4),
          ('w2', 'c1', 5),
          ('m2', 'c1', 6),
          ('c4', 'c1', 7),
          ('w3', 'c1', 8),
          ('k1', null, null),
          ('m3', 'm3', 0),
          ('c5', 'm3', 1),
          ('w4', 'm3', 2),
          ('n1', 'm3', 3),
          ('w5', 'm3', 4),
          ('m4', 'm3', 5),
          ('z1', 'z1', 0),
          ('c6', 'z1', 1),
          ('w6', 'z1', 2),
        ],
      );
    },
  );

  test(
    'Given another agent\'s mail, a call and the agent\'s words; an ask you sent as its box came, a call and the agent\'s words, '
    'when they are stamped from the chat\'s start, '
    'then those after the ask are a run of their own from 0, and the ask is in none (S900).',
    () {
      final items = [
        _item(ChatItemKind.fromAgent, 'm1', 0),
        _item(ChatItemKind.toolCall, 'c1', 1),
        _item(ChatItemKind.assistantText, 'w1', 2),
        _item(ChatItemKind.yourAsk, 'a1', 3),
        _item(ChatItemKind.toolCall, 'c2', 4),
        _item(ChatItemKind.assistantText, 'w2', 5),
      ];

      final stamped = RunStamper(noRun).stampAll(items);

      expect(
        [for (final item in stamped) (item.id, item.runId, item.runAt)],
        [
          ('m1', 'm1', 0),
          ('c1', 'm1', 1),
          ('w1', 'm1', 2),
          ('a1', null, null),
          ('c2', 'c2', 0),
          ('w2', 'c2', 1),
        ],
      );
    },
  );

  test(
    'Given a call, a lone `·`, another agent\'s mail, a unit\'s step that Ruddr typed in and a call, '
    'when they are stamped from the chat\'s start, '
    'then they are one run\'s places from 0, and neither the `·` nor the step is one of them (S966).',
    () {
      final items = [
        _item(ChatItemKind.toolCall, 'c1', 0),
        _item(ChatItemKind.quietEnd, 'q1', 1),
        _item(ChatItemKind.fromAgent, 'm1', 2),
        _item(ChatItemKind.quietStart, 'w1', 3),
        _item(ChatItemKind.toolCall, 'c2', 4),
      ];

      final stamped = RunStamper(noRun).stampAll(items);

      expect(
        [for (final item in stamped) (item.id, item.runId, item.runAt)],
        [
          ('c1', 'c1', 0),
          ('q1', null, null),
          ('m1', 'c1', 1),
          ('w1', null, null),
          ('c2', 'c1', 2),
        ],
      );
    },
  );

  test(
    'Given the calls c1 and c2, with Ruddr\'s own lines among them, each as its maker marked it: a decision\'s card, its answer\'s notice, a page\'s move and a thread\'s line, '
    'when they are stamped from the chat\'s start, '
    'then c1 and c2 are c1\'s run at 0 and 1, and Ruddr\'s lines in none.',
    () {
      final items = [
        _item(ChatItemKind.toolCall, 'c1', 1),
        _ruddrs(_RuddrKind.card, 'decision:1', 2),
        _ruddrs(_RuddrKind.answer, 'answer:1', 3),
        _ruddrs(_RuddrKind.move, 'page:1:move', 4),
        _ruddrs(_RuddrKind.thread, 'thread:1', 5),
        _item(ChatItemKind.toolCall, 'c2', 6),
      ];

      final stamped = RunStamper(noRun).stampAll(items);

      expect(
        [for (final item in stamped) (item.id, item.runId, item.runAt)],
        [
          ('c1', 'c1', 0),
          ('decision:1', null, null),
          ('answer:1', null, null),
          ('page:1:move', null, null),
          ('thread:1', null, null),
          ('c2', 'c1', 1),
        ],
      );
    },
  );

  test(
    'Given the calls c1 and c2, and between them a usage limit\'s line, Ruddr\'s own, under the id of the agent\'s words w1, carrying their stamp, c1\'s run at 1, '
    'when they are stamped from the chat\'s start, '
    'then the limit\'s line keeps that place, and c2 takes the next, 2.',
    () {
      final items = [
        _item(ChatItemKind.toolCall, 'c1', 1),
        _ruddrs(
          _RuddrKind.limit,
          'w1',
          2,
        ).copyWith(runId: 'c1', runAt: 1),
        _item(ChatItemKind.toolCall, 'c2', 3),
      ];

      final stamped = RunStamper(noRun).stampAll(items);

      expect(
        [for (final item in stamped) (item.id, item.runId, item.runAt)],
        [('c1', 'c1', 0), ('w1', 'c1', 1), ('c2', 'c1', 2)],
      );
    },
  );

  test(
    'Given a rest of five calls a fill held, carrying c1\'s run at 2, and a call after it, '
    'when they are stamped from a run left untold, '
    'then the rest keeps its place, and the call takes 7, after the five it stands for.',
    () {
      final items = [
        _item(ChatItemKind.runRest, 'rest:c3', 0).copyWith(
          wholeLength: 5,
          runId: 'c1',
          runAt: 2,
        ),
        _item(ChatItemKind.toolCall, 'c8', 6),
      ];

      final stamped = RunStamper(null).stampAll(items);

      expect(
        [for (final item in stamped) (item.id, item.runId, item.runAt)],
        [('rest:c3', 'c1', 2), ('c8', 'c1', 7)],
      );
    },
  );

  group('Given a page of the calls c3 and c4,', () {
    late List<ChatItem> page;

    setUp(() {
      page = [
        _item(ChatItemKind.toolCall, 'c3', 5),
        _item(ChatItemKind.toolCall, 'c4', 6),
      ];
    });

    test(
      'when its run is read given the run "m1" open where it ends with five places, '
      'then it tells the run "m1" open with three places before the page, with none read.',
      () {
        final reader = RunReader(page, runAfter: (id: 'm1', at: 5));

        expect(reader.run, (id: 'm1', at: 3));
      },
    );

    test(
      'when its run is read back over the call c2, then your message, '
      'then it tells the run c2 begins open with one place before the page.',
      () {
        final reader = RunReader(page)
          ..take(_item(ChatItemKind.toolCall, 'c2', 4));

        final run = reader.take(_item(ChatItemKind.userText, 'p1', 3));

        expect(run, (id: 'c2', at: 1));
      },
    );

    test(
      'when its run is read back over the call c2, and its scan stops (§9.2), '
      'then the run is untold, and the page\'s calls are stamped in none.',
      () {
        final reader = RunReader(page)
          ..take(_item(ChatItemKind.toolCall, 'c2', 4));

        final stamped = RunStamper(reader.run).stampAll(page);

        expect(
          [for (final item in stamped) (item.id, item.runId, item.runAt)],
          [('c3', null, null), ('c4', null, null)],
        );
      },
    );
  });

  test(
    'Given 3000 made-up transcripts, seeded with 238, each with Ruddr\'s own lines put among its items at random, and again moved and some dropped, '
    'when each is stamped whole, and paged at every item in pages of up to 5 of the transcript\'s items, each page\'s run read back before it, given or not the run open where it ends, '
    'then every item of the transcript carries the stamp the transcript alone gives it, wherever Ruddr\'s lines stand, and Ruddr\'s lines none.',
    () {
      final random = Random(238);
      for (var history = 0; history < 3000; history++) {
        final transcript = _transcript(random);
        final expected = _Runs.of(transcript);
        final lines = _ruddrLines(random, transcript.length);
        final ruddrs = {for (final line in lines) line.id};
        final mixes = [
          _mixed(random, transcript, lines),
          _mixed(random, transcript, [
            for (final line in lines)
              if (random.nextInt(3) > 0) line,
          ]),
        ];
        final reason =
            'transcript $history: '
            '${[for (final item in transcript) _shown(item)].join(', ')}';

        for (final mixed in mixes) {
          final stamped = RunStamper(noRun).stampAll(mixed);
          expect(
            [
              for (final item in stamped) (item.id, item.runId, item.runAt),
            ],
            [
              for (final item in mixed)
                if (ruddrs.contains(item.id))
                  (item.id, null, null)
                else
                  (
                    item.id,
                    expected.places[item.id]?.id,
                    expected.places[item.id]?.at,
                  ),
            ],
            reason: reason,
          );
        }
        for (var split = 0; split <= transcript.length; split++) {
          final end = min(split + 5, transcript.length);
          final page = transcript.sublist(split, end);
          final readers = [
            RunReader(page),
            RunReader(page, runAfter: expected.openAt[end]),
          ];
          for (final reader in readers) {
            for (final item in transcript.take(split).toList().reversed) {
              if (reader.take(item) != null) break;
            }
            reader.atStart();
          }
          for (final reader in readers) {
            expect(
              [
                for (final item in RunStamper(reader.run).stampAll(page))
                  (item.id, item.runId, item.runAt),
              ],
              [
                for (final item in page)
                  (
                    item.id,
                    expected.places[item.id]?.id,
                    expected.places[item.id]?.at,
                  ),
              ],
              reason: '$reason, split at $split',
            );
          }
        }
      }
    },
  );
}

/// [kind]'s item [id] at [minute] past 10:00 on 28 November, the
/// transcript's, marked so as its adapters mark it (S242).
ChatItem _item(ChatItemKind kind, String id, int minute) =>
    _line(kind, id, minute).copyWith(fromTranscript: true);

/// [kind]'s line [id] at [minute] past 10:00 on 28 November, as Ruddr makes
/// its own: unmarked.
ChatItem _line(ChatItemKind kind, String id, int minute) => ChatItem(
  id: id,
  kind: kind,
  toolCallId: kind == ChatItemKind.toolCall ? id : null,
  truncated: false,
  running: false,
  queued: false,
  at: _at(minute),
);

/// The kinds of Ruddr's own lines the thread draws, as the server's
/// records make them.
enum _RuddrKind { card, answer, move, thread, paused, limit }

/// Ruddr's own line of [kind], [id], at [minute].
ChatItem _ruddrs(_RuddrKind kind, String id, int minute) => switch (kind) {
  _RuddrKind.card => _line(
    ChatItemKind.decisionCard,
    id,
    minute,
  ).copyWith(decisionId: 1),
  // An answer's information line, a notice as the transcript's are (S182).
  _RuddrKind.answer => _line(ChatItemKind.notice, id, minute),
  _RuddrKind.move => _line(ChatItemKind.pageLine, id, minute).copyWith(
    pageId: 1,
    pageEntry: PageEntry(kind: PageEntryKind.move, at: _at(minute)),
  ),
  _RuddrKind.thread => _line(
    ChatItemKind.threadLine,
    id,
    minute,
  ).copyWith(threadId: 1),
  _RuddrKind.paused => _line(ChatItemKind.paused, id, minute),
  _RuddrKind.limit => _line(ChatItemKind.notice, id, minute),
};

/// A made-up transcript of 0 to 20 items, each drawn by the thread or not.
List<ChatItem> _transcript(Random random) => [
  for (var n = 0, count = random.nextInt(21); n < count; n++)
    switch (random.nextInt(9)) {
      0 => _item(ChatItemKind.userText, 'p$n', n),
      1 => _item(ChatItemKind.assistantText, 'w$n', n),
      2 || 3 => _item(ChatItemKind.toolCall, 'c$n', n),
      4 => _item(ChatItemKind.toolResult, 'o$n', n),
      5 => _item(ChatItemKind.fromAgent, 'm$n', n),
      6 => _item(ChatItemKind.compaction, 'k$n', n),
      7 => _item(ChatItemKind.notice, 'z$n', n).copyWith(ruddrResume: true),
      _ => _item(ChatItemKind.notice, 'n$n', n),
    },
];

/// Ruddr's own lines for a transcript of [length] items, 0 to 6 of them,
/// each of a kind the thread draws.
List<ChatItem> _ruddrLines(Random random, int length) => [
  for (var n = 0, count = random.nextInt(7); n < count; n++)
    _ruddrs(
      _RuddrKind.values[random.nextInt(_RuddrKind.values.length - 1)],
      'ruddr:$n',
      random.nextInt(length + 1),
    ),
];

/// [transcript]'s items in their order, [lines] put among them at random.
List<ChatItem> _mixed(
  Random random,
  List<ChatItem> transcript,
  List<ChatItem> lines,
) {
  final mixed = [...transcript];
  for (final line in lines) {
    mixed.insert(random.nextInt(mixed.length + 1), line);
  }
  return mixed;
}

/// [item] as a reason shows it.
String _shown(ChatItem item) => item.id;

/// [minute] minutes past 10:00 on 28 November.
DateTime _at(int minute) => DateTime.utc(2026, 11, 28, 10, minute);

/// The runs a transcript's items hold, read forward from the chat's start
/// by the rule itself (S238): your message and a compaction end the run
/// open, Ruddr's resume begins one of its own, and every other item the
/// thread draws is the next place of the run open, or the first of a new
/// one; a call's output is none.
final class _Runs {
  _Runs._(this.places, this.openAt);

  /// [transcript]'s.
  factory _Runs.of(List<ChatItem> transcript) {
    final places = <String, ({String id, int at})>{};
    final openAt = <OpenRun>[];
    String? run;
    var at = 0;
    for (final item in transcript) {
      openAt.add((id: run, at: run == null ? 0 : at));
      switch (item.kind) {
        case ChatItemKind.userText || ChatItemKind.compaction:
          run = null;
        case ChatItemKind.toolResult:
          break;
        case ChatItemKind.notice when item.ruddrResume == true:
          run = item.id;
          at = 0;
          places[item.id] = (id: run, at: at++);
        default:
          if (run == null) {
            run = item.id;
            at = 0;
          }
          places[item.id] = (id: run, at: at++);
      }
    }
    openAt.add((id: run, at: run == null ? 0 : at));
    return _Runs._(places, openAt);
  }

  /// Each placed item's run and place, by its id.
  final Map<String, ({String id, int at})> places;

  /// The run open before each item, and after the last.
  final List<OpenRun> openAt;
}
