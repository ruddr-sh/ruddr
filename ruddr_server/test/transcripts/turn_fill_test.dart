import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/turn_fill.dart';
import 'package:test/test.dart';

/// What fills a chat's view above its turn (A170; chat.md, A chat opens
/// filled): the thread's pieces counted from the turn's foot up against
/// the view's height, and one piece more, each run held as it shows open,
/// its last four lines, the lines before them a rest; the rules its tests
/// through a chat's model don't reach (test/chats/chat_fill_test.dart).
void main() {
  /// [kind]'s item [id] at [minute] past 10:00 on 27 November, with [text]
  /// and [messageId], the transcript's, marked so as its adapters mark it
  /// (S242).
  ChatItem item(
    ChatItemKind kind,
    String id,
    int minute, {
    String? text,
    String? messageId,
  }) => ChatItem(
    id: id,
    kind: kind,
    text: text,
    messageId: messageId ?? (kind == ChatItemKind.assistantText ? id : null),
    toolCallId: kind == ChatItemKind.toolCall ? id : null,
    truncated: false,
    running: false,
    queued: false,
    at: DateTime.utc(2026, 11, 27, 10, minute),
    fromTranscript: true,
  );

  ChatItem yours(String id, int minute) =>
      item(ChatItemKind.userText, id, minute, text: 'Go on.');
  ChatItem words(String id, int minute) =>
      item(ChatItemKind.assistantText, id, minute, text: 'Done.');
  ChatItem call(String id, int minute) =>
      item(ChatItemKind.toolCall, id, minute);
  ChatItem compaction(String id, int minute) =>
      item(ChatItemKind.compaction, id, minute);

  /// [items], each read with the page cursor [page].
  List<Held> readWith(String page, List<ChatItem> items) => [
    for (final each in items) (item: each, from: page),
  ];

  /// A view [height] tall, whose bubble of one line is 20 high, a run or
  /// a line alone 10, and a card 50.
  FillView viewOf(double height) => FillView(
    height: height,
    charsPerLine: 40,
    lineHeight: 10,
    bubbleExtra: 10,
    rowHeight: 10,
    cardHeight: 50,
  );

  /// The ids of what [filled] holds, in order.
  List<String> idsOf(Filled filled) => [
    for (final held in filled.held) held.item.id,
  ];

  /// Where the turns stand above what a fill read: a turn of yours that
  /// ended, as the page above it says.
  final endedTurnOfYours = ChatPageLead(
    yours: true,
    turnEnded: true,
    yourCalls: [],
  );

  /// Six turns of yours above, each your message and its one-line reply,
  /// read with page `p2`.
  final sixTurns = readWith('p2', [
    for (var turn = 1; turn <= 6; turn++) ...[
      yours('y$turn', turn * 2),
      words('w$turn', turn * 2 + 1),
    ],
  ]);

  group(
    'Given a turn of one call under six turns of yours, more history above them, '
    'and a view 100 high,',
    () {
      late Filled filled;

      setUpAll(() {
        filled = fillAbove(
          above: sixTurns,
          lead: endedTurnOfYours,
          before: 'p3',
          turn: [call('c1', 20)],
          turnBefore: 'p1',
          view: viewOf(100),
        );
      });

      test('when it is filled, '
          'then it holds the bubbles that pass the view and one more.', () {
        expect(idsOf(filled), ['y4', 'w4', 'y5', 'w5', 'y6', 'w6']);
      });

      test('when it is filled, '
          'then a scroll up reads on from the page that holds its first.', () {
        expect(filled.before, 'p2');
      });

      test('when it is filled, '
          'then its turns stand as a turn of yours that ended.', () {
        expect(
          (filled.lead?.yours, filled.lead?.turnEnded),
          (true, true),
        );
      });
    },
  );

  test(
    'Given a turn of one call under six turns of yours, the three newest read with page p2, the three oldest with page p3, '
    'and a view 100 high, '
    'when it is filled from your fourth turn, the first of page p2, '
    'then a scroll up reads on from page p3, which holds your third turn above it.',
    () {
      final filled = fillAbove(
        above: [
          ...readWith('p3', [for (final held in sixTurns.take(6)) held.item]),
          ...readWith('p2', [for (final held in sixTurns.skip(6)) held.item]),
        ],
        lead: endedTurnOfYours,
        before: 'p4',
        turn: [call('c1', 20)],
        turnBefore: 'p1',
        view: viewOf(100),
      );

      expect((idsOf(filled).first, filled.before), ('y4', 'p3'));
    },
  );

  test(
    'Given a turn of one call under two turns of yours, more history above them, '
    'and a view 100 high, '
    'when it is filled, '
    'then it asks for the page above.',
    () {
      final filled = fillAbove(
        above: sixTurns.skip(8).toList(),
        lead: endedTurnOfYours,
        before: 'p3',
        turn: [call('c1', 20)],
        turnBefore: 'p1',
        view: viewOf(100),
      );

      expect(filled.filled, isFalse);
    },
  );

  group(
    "Given your message, ten calls and the reply, read with page p2 from the chat's start, above a turn of yours,",
    () {
      late Filled filled;

      setUpAll(() {
        filled = fillAbove(
          above: readWith('p2', [
            yours('y1', 0),
            for (var n = 1; n <= 10; n++) call('c$n', n),
            words('w1', 11),
          ]),
          lead: null,
          before: null,
          turn: [yours('y2', 20)],
          turnBefore: 'p1',
          view: viewOf(1000),
        );
      });

      test('when it is filled, '
          'then the run holds a rest of six lines and its last four.', () {
        expect(idsOf(filled), [
          'y1',
          'rest:c1',
          'c7',
          'c8',
          'c9',
          'c10',
          'w1',
        ]);
      });

      test('when it is filled, '
          'then the rest stands for six lines.', () {
        expect(filled.held[1].item.wholeLength, 6);
      });

      test(
        'when it is filled, '
        "then the rest reads back from the page that holds its run's last four.",
        () {
          expect(filled.held[1].item.wholeAt, 'p2');
        },
      );

      test('when it is filled, '
          "then the rest is a run's rest.", () {
        expect(filled.held[1].item.kind, ChatItemKind.runRest);
      });
    },
  );

  test(
    "Given your message and ten calls above a turn of two more calls, from the chat's start, "
    'when it is filled, '
    'then the run holds a rest of eight lines and two lines above the turn.',
    () {
      final filled = fillAbove(
        above: readWith('p2', [
          yours('y1', 0),
          for (var n = 1; n <= 10; n++) call('c$n', n),
        ]),
        lead: null,
        before: null,
        turn: [call('c11', 11), call('c12', 12)],
        turnBefore: 'p1',
        view: viewOf(1000),
      );

      expect(
        [
          for (final held in filled.held)
            '${held.item.id}${held.item.wholeLength ?? ''}',
        ],
        ['y1', 'rest:c18', 'c9', 'c10'],
      );
    },
  );

  test(
    "Given your message and six calls above a turn of four more calls, from the chat's start, "
    'when it is filled, '
    "then the run's lines above the turn are a rest read back from the turn's cursor.",
    () {
      final filled = fillAbove(
        above: readWith('p2', [
          yours('y1', 0),
          for (var n = 1; n <= 6; n++) call('c$n', n),
        ]),
        lead: null,
        before: null,
        turn: [for (var n = 7; n <= 10; n++) call('c$n', n)],
        turnBefore: 'p1',
        view: viewOf(1000),
      );

      expect(
        [
          for (final held in filled.held)
            '${held.item.id} ${held.item.wholeLength} ${held.item.wholeAt}',
        ],
        ['y1 null null', 'rest:c1 6 p1'],
      );
    },
  );

  group(
    'Given ten calls read with page p3, more history above them, over your message and its reply above a turn of one call, '
    'and a view 40 high,',
    () {
      late Filled filled;

      setUpAll(() {
        filled = fillAbove(
          above: [
            ...readWith('p3', [for (var n = 1; n <= 10; n++) call('c$n', n)]),
            ...readWith('p2', [yours('y1', 11), words('w1', 12)]),
          ],
          lead: endedTurnOfYours,
          before: 'p4',
          turn: [call('c11', 20)],
          turnBefore: 'p1',
          view: viewOf(40),
        );
      });

      test('when it is filled, '
          'then the run at its top holds its last four lines alone.', () {
        expect(idsOf(filled), ['c7', 'c8', 'c9', 'c10', 'y1', 'w1']);
      });

      test(
        'when it is filled, '
        "then a scroll up reads on from the page that holds the run's fourth line from the end.",
        () {
          expect(filled.before, 'p3');
        },
      );
    },
  );

  test(
    'Given your message and its reply, '
    "then a member's mail, six calls and the agent's words in the turn it started, from the chat's start, "
    'when it is filled, '
    "then the rest of the mail's run says the turn after it isn't yours.",
    () {
      final filled = fillAbove(
        above: readWith('p2', [
          yours('y1', 0),
          words('w1', 1),
          item(ChatItemKind.fromAgent, 'm1', 2, text: 'Review it.'),
          for (var n = 1; n <= 6; n++) call('c$n', n + 2),
          words('w2', 9),
        ]),
        lead: null,
        before: null,
        turn: [yours('y2', 20)],
        turnBefore: 'p1',
        view: viewOf(1000),
      );

      final rest = filled.held.singleWhere(
        (held) => held.item.kind == ChatItemKind.runRest,
      );
      expect(
        (rest.item.id, rest.item.wholeLength, rest.item.lead?.yours),
        ('rest:m1', 4, false),
      );
    },
  );

  test('Given a rest of five calls a fill held, '
      "then five calls more, from the chat's start, above a turn of yours, "
      'when it is filled again, '
      'then one rest stands for both, named by the first call.', () {
    final filled = fillAbove(
      above: [
        ...readWith('p2', [yours('y1', 0)]),
        (
          item: ChatItem(
            id: 'rest:c1',
            kind: ChatItemKind.runRest,
            truncated: false,
            running: false,
            queued: false,
            wholeLength: 5,
            wholeAt: 'p2',
            lead: ChatPageLead(yours: true, turnEnded: false, yourCalls: []),
            at: DateTime.utc(2026, 11, 27, 10, 1),
            fromTranscript: true,
          ),
          from: 'p2',
        ),
        ...readWith('p1', [for (var n = 6; n <= 10; n++) call('c$n', n)]),
      ],
      lead: null,
      before: null,
      turn: [yours('y2', 20)],
      turnBefore: 'p0',
      view: viewOf(1000),
    );

    expect(
      [
        for (final held in filled.held)
          '${held.item.id}${held.item.wholeLength ?? ''}',
      ],
      ['y1', 'rest:c16', 'c7', 'c8', 'c9', 'c10'],
    );
  });

  group(
    'Given your message, ten calls, a compaction, ten calls more and the reply, read with page p2, under a turn of yours read with page p3, more history above them, all above a turn of yours,',
    () {
      late List<Held> above;

      setUp(() {
        above = [
          ...readWith('p3', [yours('y0', 0), words('w0', 1)]),
          ...readWith('p2', [
            yours('y1', 2),
            for (var n = 1; n <= 10; n++) call('c$n', 2 + n),
            compaction('k1', 13),
            for (var n = 11; n <= 20; n++) call('c$n', 3 + n),
            words('w1', 24),
          ]),
        ];
      });

      Filled filledFor(double height) => fillAbove(
        above: above,
        lead: endedTurnOfYours,
        before: 'p4',
        turn: [yours('y2', 30)],
        turnBefore: 'p1',
        view: viewOf(height),
      );

      test(
        'when a view 70 high is filled, '
        'then the run across the compaction takes one row of it: it holds your message above it, and one piece more (S1032).',
        () {
          expect(idsOf(filledFor(70)).first, 'w0');
        },
      );

      test(
        'when a view 70 high is filled, '
        'then the calls on each side of the compaction are a rest and the last four of them, the compaction between them.',
        () {
          expect(
            [
              for (final held in filledFor(70).held)
                '${held.item.id}${held.item.wholeLength ?? ''}',
            ],
            [
              'w0',
              'y1',
              'rest:c16',
              'c7',
              'c8',
              'c9',
              'c10',
              'k1',
              'rest:c116',
              'c17',
              'c18',
              'c19',
              'c20',
              'w1',
            ],
          );
        },
      );

      test(
        'when a view 40 high is filled, the run its top, '
        'then it is held from above the compaction, never from the calls after it alone (S1032).',
        () {
          expect(idsOf(filledFor(40)).take(6), [
            'c7',
            'c8',
            'c9',
            'c10',
            'k1',
            'rest:c11',
          ]);
        },
      );
    },
  );

  test(
    'Given a compaction, two calls, the reply and a turn of yours, more history above them, and a view 40 high, '
    'when it is filled, '
    'then it asks for the page above, which the compaction\'s run may go on in (S1032).',
    () {
      final filled = fillAbove(
        above: readWith('p2', [
          compaction('k1', 1),
          call('c1', 2),
          call('c2', 3),
          words('w1', 4),
        ]),
        lead: endedTurnOfYours,
        before: 'p3',
        turn: [yours('y2', 20)],
        turnBefore: 'p1',
        view: viewOf(40),
      );

      expect(filled.filled, isFalse);
    },
  );

  test(
    'Given six calls, the reply and a turn of yours, no run open as they begin, more history above them, and a view 40 high, '
    'when it is filled, '
    'then it asks for the page above, whose compaction the calls may follow (S1032).',
    () {
      final filled = fillAbove(
        above: readWith('p2', [
          for (var n = 1; n <= 6; n++) call('c$n', n),
          words('w1', 7),
        ]),
        lead: ChatPageLead(
          yours: true,
          turnEnded: false,
          yourCalls: [],
          runAt: 0,
        ),
        before: 'p3',
        turn: [yours('y2', 20)],
        turnBefore: 'p1',
        view: viewOf(40),
      );

      expect(filled.filled, isFalse);
    },
  );

  test(
    'Given six calls of a run that ten more began above them, the reply and a turn of yours, more history above them, and a view 40 high, '
    'when it is filled, '
    'then it holds the last four of them and the reply, and reads no page above.',
    () {
      final filled = fillAbove(
        above: readWith('p2', [
          for (var n = 11; n <= 16; n++) call('c$n', n),
          words('w1', 17),
        ]),
        lead: ChatPageLead(
          yours: true,
          turnEnded: false,
          yourCalls: [],
          runId: 'c1',
          runAt: 10,
        ),
        before: 'p3',
        turn: [yours('y2', 20)],
        turnBefore: 'p1',
        view: viewOf(40),
      );

      expect(filled.filled, isTrue);
      expect(idsOf(filled), ['c13', 'c14', 'c15', 'c16', 'w1']);
    },
  );

  test(
    "Given a phone's view 700 high and a desktop's 1300 high, whose lines are longer, "
    'when the largest view is taken, '
    "then it is 1300 high with the desktop's lines.",
    () {
      ChatView viewOf(String form, double height, double textWidth) => ChatView(
        form: form,
        height: height,
        textWidth: textWidth,
        lineHeight: 20,
        glyphWidth: 8,
        bubbleExtra: 24,
        rowHeight: 28,
        cardHeight: 120,
      );

      final largest = FillView.largest([
        viewOf('phone', 700, 320),
        viewOf('desktop', 1300, 800),
      ])!;

      expect((largest.height, largest.charsPerLine), (1300, 100));
    },
  );
}
