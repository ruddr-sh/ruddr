import 'dart:async';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/reconnecting.dart' show backoff;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;
import 'package:flutter/rendering.dart' show RenderSliver;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/motion.dart';
import 'from_agents_test.dart' show lineOf, tapLine;
import 'queue_test.dart' show inThread;
import 'thread_end_test.dart' as ended;
import 'thread_leave_test.dart' show threadScroll;
import 'your_turns_test.dart' show bubbleOf;

/// An item of Retry fix's transcript, as the server pages it: [id], of
/// [kind], at [minute] past 14:00 on 2026-11-06, an hour after its chat was
/// made. A call is Bash's, running [command]; a job's notice names the call
/// [callId] left running; a mail comes from the reviewer in t12.
wire.ChatItem said(
  String id,
  wire.ChatItemKind kind,
  int minute, {
  String? text,
  String? command,
  String? callId,
}) => wire.ChatItem(
  id: id,
  kind: kind,
  text: text,
  truncated: false,
  toolName: command == null ? null : 'Bash',
  toolSummary: command,
  toolCallId: callId,
  running: false,
  queued: false,
  fromTerminal: kind == wire.ChatItemKind.fromAgent ? 't12' : null,
  fromName: kind == wire.ChatItemKind.fromAgent ? 'reviewer' : null,
  at: DateTime.utc(2026, 11, 6, 14, minute),
);

/// Your message on Retry fix, which starts a turn of yours.
final yourAsk = said(
  'ask',
  wire.ChatItemKind.userText,
  0,
  text: 'Make the retry back off on a dropped connection.',
);

/// The agent's words that end the turn of yours in the mail's chat.
const backingOff = 'Each retry waits longer now.';

/// The reviewer's mail after them, which starts a turn you didn't start.
const reviewed = 'approved: the retry, with one note on its limit.';

/// The agent's last words in the turn the reviewer's mail started.
const limited = 'The retry stops after five tries now.';

/// The agent's last words in the turn your message started.
const backedOff = 'The retry backs off now, up to a minute.';

/// The agent's words after the notice of the job a call of yours left
/// running.
const passing = 'The sync suite passes.';

/// The agent's words before the reviewer's mail, in a turn that began
/// further back than the server scans.
const planned = 'A limit on the retries comes next.';

/// The page of Retry fix's thread before its newest, from the chat's start:
/// your message, the agent's words that end its turn, the reviewer's mail
/// and the agent's first call on it.
final mailTurnStart = wire.ChatPage(
  items: [
    yourAsk,
    said('backing-off', wire.ChatItemKind.assistantText, 1, text: backingOff),
    said('mail', wire.ChatItemKind.fromAgent, 5, text: reviewed),
    said('log', wire.ChatItemKind.toolCall, 6, command: 'git log -3'),
  ],
);

/// Retry fix's newest page, inside the turn the reviewer's mail started on
/// the page before it, saying where its turns stand as [lead] does: the
/// agent's words on the note, a call, and its last words.
wire.ChatPage mailTurnNewest({required wire.ChatPageLead? lead}) =>
    wire.ChatPage(
      items: [
        said(
          'note',
          wire.ChatItemKind.assistantText,
          7,
          text: 'The note asks for a limit of five tries.',
        ),
        said(
          'test',
          wire.ChatItemKind.toolCall,
          8,
          command: 'flutter test test/sync/retry_test.dart',
        ),
        said('limited', wire.ChatItemKind.assistantText, 9, text: limited),
      ],
      before: 'older',
      lead: lead,
    );

/// Retry fix's pages in a turn the reviewer's mail started, each saying
/// where the turns stand as it begins, all of them lines of one run, by
/// where they end: the newest, the agent's words on the note, three calls
/// and its last words; then, before it, a call and words, and two pages of
/// two calls each; and before those, from the chat's start, the page with
/// the mail.
final runPages = {
  null: wire.ChatPage(
    items: [
      said(
        'note',
        wire.ChatItemKind.assistantText,
        40,
        text: 'The note asks for a limit of five tries.',
      ),
      said('sync-test', wire.ChatItemKind.toolCall, 41, command: 'dart test'),
      said('queue-test', wire.ChatItemKind.toolCall, 42, command: 'git diff'),
      said('analyze', wire.ChatItemKind.toolCall, 43, command: 'dart analyze'),
      said('limited', wire.ChatItemKind.assistantText, 44, text: limited),
    ],
    before: 'p1',
    lead: wire.ChatPageLead(yours: false, turnEnded: true, yourCalls: []),
  ),
  'p1': wire.ChatPage(
    items: [
      said('log-2', wire.ChatItemKind.toolCall, 30, command: 'git log -3'),
      said(
        'loop',
        wire.ChatItemKind.assistantText,
        31,
        text: 'The limit goes in the retry loop.',
      ),
    ],
    before: 'p2',
    lead: wire.ChatPageLead(yours: false, turnEnded: false, yourCalls: []),
  ),
  'p2': wire.ChatPage(
    items: [
      said('grep', wire.ChatItemKind.toolCall, 20, command: 'grep -rn retry'),
      said('status', wire.ChatItemKind.toolCall, 21, command: 'git status'),
    ],
    before: 'p3',
    lead: wire.ChatPageLead(yours: false, turnEnded: false, yourCalls: []),
  ),
  'p3': wire.ChatPage(
    items: [
      said('fetch', wire.ChatItemKind.toolCall, 10, command: 'git fetch'),
      said('switch', wire.ChatItemKind.toolCall, 11, command: 'git switch'),
    ],
    before: 'p4',
    lead: wire.ChatPageLead(yours: false, turnEnded: false, yourCalls: []),
  ),
  'p4': mailTurnStart,
};

/// [pages], whose newest page ends a run of a turn the reviewer's mail
/// started, with that run going on over 23 pages before it, longer than a
/// short thread reads back on its own (L100): each, `<cursor>1` to
/// `<cursor>23`, a call; then, from the chat's start, the page with the
/// mail, `<cursor>24`.
Map<String?, wire.ChatPage> longer(
  Map<String?, wire.ChatPage> pages, {
  required String cursor,
}) => {
  null: pages[null]!,
  for (var page = 1; page <= 23; page++)
    '$cursor$page': wire.ChatPage(
      items: [
        said(
          '$cursor-call-$page',
          wire.ChatItemKind.toolCall,
          29 - page,
          command: 'dart test part $page',
        ),
      ],
      before: '$cursor${page + 1}',
      lead: wire.ChatPageLead(yours: false, turnEnded: false, yourCalls: []),
    ),
  '${cursor}24': mailTurnStart,
};

/// Retry fix's pages under a folded run, by where they end: the newest, the
/// last two calls of a run in a turn the reviewer's mail started, then
/// twelve turns of yours, each your message and the agent's reply, more than
/// the window holds; before it, three pages of that run's calls; and before
/// those, from the chat's start, the page with the mail.
final fullPages = {
  null: wire.ChatPage(
    items: [
      said('fix-format', wire.ChatItemKind.toolCall, 29, command: 'dart fix'),
      said('fix-test', wire.ChatItemKind.toolCall, 30, command: 'dart test'),
      for (var turn = 0; turn < 12; turn++) ...[
        said(
          'ask-$turn',
          wire.ChatItemKind.userText,
          31 + 2 * turn,
          text:
              'Step $turn: make the retry wait longer after each dropped '
              'connection, and say in the log how long it waits.',
        ),
        said(
          'reply-$turn',
          wire.ChatItemKind.assistantText,
          32 + 2 * turn,
          text:
              'Step $turn is in: each retry waits twice as long as the one '
              'before it, up to a minute, and the log names the wait.',
        ),
      ],
    ],
    before: 'q1',
    lead: wire.ChatPageLead(yours: false, turnEnded: false, yourCalls: []),
  ),
  'q1': wire.ChatPage(
    items: [
      said('lint', wire.ChatItemKind.toolCall, 20, command: 'dart analyze'),
      said('diff', wire.ChatItemKind.toolCall, 21, command: 'git diff'),
    ],
    before: 'q2',
    lead: wire.ChatPageLead(yours: false, turnEnded: false, yourCalls: []),
  ),
  'q2': wire.ChatPage(
    items: [
      said('grep', wire.ChatItemKind.toolCall, 14, command: 'grep -rn retry'),
      said('status', wire.ChatItemKind.toolCall, 15, command: 'git status'),
    ],
    before: 'q3',
    lead: wire.ChatPageLead(yours: false, turnEnded: false, yourCalls: []),
  ),
  'q3': wire.ChatPage(
    items: [
      said('fetch', wire.ChatItemKind.toolCall, 8, command: 'git fetch'),
      said('switch', wire.ChatItemKind.toolCall, 9, command: 'git switch'),
    ],
    before: 'q4',
    lead: wire.ChatPageLead(yours: false, turnEnded: false, yourCalls: []),
  ),
  'q4': mailTurnStart,
};

/// Retry fix's newest page once more than a page of the run of [runPages]
/// came while the connection was down: two calls and the agent's words on
/// them, after the page that was newest.
final laterRun = wire.ChatPage(
  items: [
    said('retry-test', wire.ChatItemKind.toolCall, 50, command: 'dart test'),
    said('format', wire.ChatItemKind.toolCall, 51, command: 'dart format .'),
    said(
      'formatted',
      wire.ChatItemKind.assistantText,
      52,
      text: 'The retry code is formatted.',
    ),
  ],
  before: 'between',
  lead: wire.ChatPageLead(yours: false, turnEnded: true, yourCalls: []),
);

/// Where each page of Retry fix's the app read ends, in the order it asked.
List<String?> pagesRead(FakeApi api) => [
  for (final call in api.calls)
    if (call case ['page', 1, final String? before]) before,
];

/// Where [text] shows in the open chat's thread, or null while it doesn't.
Rect? whereShown(WidgetTester tester, String text) {
  final shown = inThread(text);
  return shown.evaluate().isEmpty ? null : tester.getRect(shown);
}

/// Lets Retry fix's page that ends at [before], held on its way, come, and
/// the window take it: the page comes in one frame, and the window builds
/// with it in the next.
Future<void> letCome(
  WidgetTester tester,
  FakeApi api, {
  required String? before,
}) async {
  api.letPageCome(1, before: before);
  await deliver(tester);
}

/// Brings [item] on Retry fix's stream, and lets the window take it.
Future<void> bring(WidgetTester tester, FakeApi api, wire.ChatItem item) async {
  api.chats[1]!.last.add(
    wire.ChatEvent(kind: wire.ChatEventKind.items, items: [item]),
  );
  await deliver(tester);
}

/// Ends Retry fix's stream, as a dropped connection does, and lets it start
/// over: the window opens it again after its first wait, and its resync
/// comes, after which the thread reads its newest page again.
Future<void> startOver(WidgetTester tester, FakeApi api) async {
  unawaited(api.chats[1]!.last.close());
  await tester.pump(backoff(0));
  api.chats[1]!.last.add(wire.ChatEvent(kind: wire.ChatEventKind.resync));
  await deliver(tester);
}

/// Has Retry fix's stream say Claude deletes the chat's history from [at],
/// and lets the window take it.
Future<void> expiresOn(WidgetTester tester, FakeApi api, DateTime at) async {
  api.chats[1]!.last.add(
    wire.ChatEvent(
      kind: wire.ChatEventKind.historyExpiry,
      historyExpiresAt: at,
    ),
  );
  await deliver(tester);
}

/// How tall what the open chat's thread draws is: its scroll view's content
/// as laid out.
double drawnHeight(WidgetTester tester) => tester
    .renderObject<RenderSliver>(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.byType(SliverPadding),
      ),
    )
    .geometry!
    .scrollExtent;

/// Makes the window as tall as the open chat's thread needs for what it
/// draws, and [room] more, for the rest of the test.
Future<void> fitWindow(WidgetTester tester, {required double room}) async {
  final free = threadScroll(tester).viewportDimension - drawnHeight(tester);
  final size = tester.view.physicalSize;
  tester.view.physicalSize = Size(
    size.width,
    size.height - (free - room) * tester.view.devicePixelRatio,
  );
  addTearDown(tester.view.resetPhysicalSize);
  await settle(tester);
}

void main() {
  group(
    "Given Retry fix open, its newest page on its way inside a turn the reviewer's mail started on the page before it, as the newest page's lead says, and the page before it held,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..pages[(1, null)] = mailTurnNewest(
            lead: wire.ChatPageLead(
              yours: false,
              turnEnded: false,
              yourCalls: [],
            ),
          )
          ..pages[(1, 'older')] = mailTurnStart
          ..heldPages.addAll({(1, null), (1, 'older')});
      });

      testWidgets('when the newest page comes, '
          "then the agent's last words are the line its run rests on.", (
        tester,
      ) async {
        await ended.openRetryFix(tester, api);

        await letCome(tester, api, before: null);

        expect(lineOf(limited), findsOneWidget);
      });

      testWidgets('when the page before it comes after the newest, '
          "then the agent's last words stay where the newest page drew them.", (
        tester,
      ) async {
        await ended.openRetryFix(tester, api);
        await letCome(tester, api, before: null);
        final drawn = whereShown(tester, limited);

        await letCome(tester, api, before: 'older');
        await settle(tester);

        expect(whereShown(tester, limited), allOf(isNotNull, equals(drawn)));
      });
    },
  );

  group(
    "Given Retry fix open, its newest page on its way inside a turn your message started on the page before it, as the newest page's lead says, and the page before it held,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..pages[(1, null)] = wire.ChatPage(
            items: [
              said(
                'test',
                wire.ChatItemKind.toolCall,
                2,
                command: 'flutter test test/sync/retry_test.dart',
              ),
              said(
                'backed-off',
                wire.ChatItemKind.assistantText,
                3,
                text: backedOff,
              ),
            ],
            before: 'older',
            lead: wire.ChatPageLead(
              yours: true,
              turnEnded: false,
              yourCalls: [],
            ),
          )
          ..pages[(1, 'older')] = wire.ChatPage(
            items: [
              yourAsk,
              said('log', wire.ChatItemKind.toolCall, 1, command: 'git log -3'),
            ],
          )
          ..heldPages.addAll({(1, null), (1, 'older')});
      });

      testWidgets('when the newest page comes, '
          "then the agent's words are a bubble.", (tester) async {
        await ended.openRetryFix(tester, api);

        await letCome(tester, api, before: null);

        expect(bubbleOf(backedOff), findsOneWidget);
      });

      testWidgets('when the page before it comes after the newest, '
          "then the agent's words stay where the newest page drew them.", (
        tester,
      ) async {
        await ended.openRetryFix(tester, api);
        await letCome(tester, api, before: null);
        final drawn = whereShown(tester, backedOff);

        await letCome(tester, api, before: 'older');
        await settle(tester);

        expect(whereShown(tester, backedOff), allOf(isNotNull, equals(drawn)));
      });
    },
  );

  group(
    "Given Retry fix open, its newest page on its way with a finished job's notice right after the agent's words in a turn the reviewer's mail started, the job's call named by the newest page's lead as made in a turn of yours, and the page before it, whose lead names no call, held,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..pages[(1, null)] = wire.ChatPage(
            items: [
              said(
                'done',
                wire.ChatItemKind.notice,
                20,
                text:
                    'Background command "flutter test" completed (exit code 0)',
                callId: 'suite',
              ),
              said(
                'passing',
                wire.ChatItemKind.assistantText,
                21,
                text: passing,
              ),
            ],
            before: 'older',
            lead: wire.ChatPageLead(
              yours: false,
              turnEnded: true,
              yourCalls: ['suite'],
            ),
          )
          ..pages[(1, 'older')] = wire.ChatPage(
            items: [
              said('mail', wire.ChatItemKind.fromAgent, 10, text: reviewed),
              said(
                'limit-in',
                wire.ChatItemKind.assistantText,
                11,
                text: 'The limit is in.',
              ),
            ],
            before: 'oldest',
            lead: wire.ChatPageLead(
              yours: true,
              turnEnded: true,
              yourCalls: [],
            ),
          )
          ..heldPages.addAll({(1, null), (1, 'older'), (1, 'oldest')});
      });

      testWidgets('when the newest page comes, '
          "then the agent's words after the notice are a bubble.", (
        tester,
      ) async {
        await ended.openRetryFix(tester, api);

        await letCome(tester, api, before: null);

        expect(bubbleOf(passing), findsOneWidget);
      });

      testWidgets('when the page before it comes after the newest, '
          "then the agent's words after the notice stay a bubble.", (
        tester,
      ) async {
        await ended.openRetryFix(tester, api);
        await letCome(tester, api, before: null);

        await letCome(tester, api, before: 'older');
        await settle(tester);

        expect(bubbleOf(passing), findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, the agent's call and last words in a turn the reviewer's mail started, as its lead says, and the page before it, which begins at that mail after a turn longer than the server scans, on its way, "
    'when that page comes saying nothing of where its turns stand, '
    "then the agent's last words stay the line its run rests on.",
    (tester) async {
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(
          items: [
            said('check', wire.ChatItemKind.toolCall, 12, command: 'dart test'),
            said('limited', wire.ChatItemKind.assistantText, 13, text: limited),
          ],
          before: 'older',
          lead: wire.ChatPageLead(
            yours: false,
            turnEnded: false,
            yourCalls: [],
          ),
        )
        ..pages[(1, 'older')] = wire.ChatPage(
          items: [
            said('mail', wire.ChatItemKind.fromAgent, 10, text: reviewed),
          ],
          before: 'oldest',
          lead: null,
        )
        ..heldPages.addAll({(1, 'older'), (1, 'oldest')});
      await ended.openRetryFix(tester, api);

      await letCome(tester, api, before: 'older');
      await settle(tester);

      expect(lineOf(limited), findsOneWidget);
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, the agent's call and last words in a turn the reviewer's mail started, as its lead says, and the page before it on its way, which begins at that mail after a turn longer than the server scans and repeats the newest page's call and words, "
    'when that page comes saying nothing of where its turns stand, '
    "then the agent's last words stay the line its run rests on.",
    (tester) async {
      final check = said(
        'check',
        wire.ChatItemKind.toolCall,
        12,
        command: 'dart test',
      );
      final words = said(
        'limited',
        wire.ChatItemKind.assistantText,
        13,
        text: limited,
      );
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(
          items: [check, words],
          before: 'older',
          lead: wire.ChatPageLead(
            yours: false,
            turnEnded: false,
            yourCalls: [],
          ),
        )
        ..pages[(1, 'older')] = wire.ChatPage(
          items: [
            said('mail', wire.ChatItemKind.fromAgent, 10, text: reviewed),
            check,
            words,
          ],
          before: 'oldest',
          lead: null,
        )
        ..heldPages.addAll({(1, 'older'), (1, 'oldest')});
      await ended.openRetryFix(tester, api);

      await letCome(tester, api, before: 'older');
      await settle(tester);

      expect(lineOf(limited), findsOneWidget);
    },
  );

  testWidgets(
    "Given Retry fix's newest page, the agent's call and last words in a turn the reviewer's mail started, as its lead says, and the four pages before it, none saying where its turns stand, as in a turn longer than the server scans: the agent's words and that mail, then three pages of calls, "
    'when the chat opens, '
    "then the agent's words before the mail are a bubble.",
    (tester) async {
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(
          items: [
            said('check', wire.ChatItemKind.toolCall, 12, command: 'dart test'),
            said('limited', wire.ChatItemKind.assistantText, 13, text: limited),
          ],
          before: 'older',
          lead: wire.ChatPageLead(
            yours: false,
            turnEnded: false,
            yourCalls: [],
          ),
        )
        ..pages[(1, 'older')] = wire.ChatPage(
          items: [
            said('planned', wire.ChatItemKind.assistantText, 8, text: planned),
            said('mail', wire.ChatItemKind.fromAgent, 10, text: reviewed),
          ],
          before: 'p2',
          lead: null,
        )
        ..pages[(1, 'p2')] = wire.ChatPage(
          items: [
            said('fetch', wire.ChatItemKind.toolCall, 6, command: 'git fetch'),
          ],
          before: 'p3',
          lead: null,
        )
        ..pages[(1, 'p3')] = wire.ChatPage(
          items: [
            said(
              'status',
              wire.ChatItemKind.toolCall,
              4,
              command: 'git status',
            ),
          ],
          before: 'p4',
          lead: null,
        )
        ..pages[(1, 'p4')] = wire.ChatPage(
          items: [
            said(
              'grep',
              wire.ChatItemKind.toolCall,
              2,
              command: 'grep -rn retry',
            ),
          ],
          before: 'p5',
          lead: null,
        )
        ..heldPages.add((1, 'p5'));

      await ended.openRetryFix(tester, api);

      expect(bubbleOf(planned), findsOneWidget);
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, a call the agent runs in a turn the reviewer's mail started, as its lead says, and the four pages before it read, none saying where its turns stand, as in a turn longer than the server scans: the agent's words and that mail, then three pages of calls, "
    "when the call ends, and the stream takes its line away with the agent's last words, "
    "then the agent's words before the mail stay a bubble.",
    (tester) async {
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(
          items: [
            said(
              'check',
              wire.ChatItemKind.toolCall,
              12,
              command: 'dart test',
            ).copyWith(running: true),
          ],
          before: 'older',
          lead: wire.ChatPageLead(
            yours: false,
            turnEnded: false,
            yourCalls: [],
          ),
        )
        ..pages[(1, 'older')] = wire.ChatPage(
          items: [
            said('planned', wire.ChatItemKind.assistantText, 8, text: planned),
            said('mail', wire.ChatItemKind.fromAgent, 10, text: reviewed),
          ],
          before: 'p2',
          lead: null,
        )
        ..pages[(1, 'p2')] = wire.ChatPage(
          items: [
            said('fetch', wire.ChatItemKind.toolCall, 6, command: 'git fetch'),
          ],
          before: 'p3',
          lead: null,
        )
        ..pages[(1, 'p3')] = wire.ChatPage(
          items: [
            said(
              'status',
              wire.ChatItemKind.toolCall,
              4,
              command: 'git status',
            ),
          ],
          before: 'p4',
          lead: null,
        )
        ..pages[(1, 'p4')] = wire.ChatPage(
          items: [
            said(
              'grep',
              wire.ChatItemKind.toolCall,
              2,
              command: 'grep -rn retry',
            ),
          ],
          before: 'p5',
          lead: null,
        )
        ..heldPages.add((1, 'p5'));
      await ended.openRetryFix(tester, api);

      api.chats[1]!.last.add(
        wire.ChatEvent(
          kind: wire.ChatEventKind.items,
          removedIds: ['check'],
          items: [
            said('limited', wire.ChatItemKind.assistantText, 13, text: limited),
          ],
        ),
      );
      await deliver(tester);
      await settle(tester);

      expect(bubbleOf(planned), findsOneWidget);
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, the agent's call and last words in a turn the reviewer's mail started, as its lead says, and the three pages before it read, none saying where its turns stand, as in a turn longer than the server scans: the agent's words, then two pages of calls, drawn as yours once none told the turn's start, "
    'when its stream starts over, its newest page now ending with your next message, '
    "then the agent's words before the run stay a bubble.",
    (tester) async {
      final check = said(
        'check',
        wire.ChatItemKind.toolCall,
        12,
        command: 'dart test',
      );
      final words = said(
        'limited',
        wire.ChatItemKind.assistantText,
        13,
        text: limited,
      );
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(
          items: [check, words],
          before: 'older',
          lead: wire.ChatPageLead(
            yours: false,
            turnEnded: false,
            yourCalls: [],
          ),
        )
        ..pages[(1, 'older')] = wire.ChatPage(
          items: [
            said('planned', wire.ChatItemKind.assistantText, 8, text: planned),
          ],
          before: 'p2',
          lead: null,
        )
        ..pages[(1, 'p2')] = wire.ChatPage(
          items: [
            said('fetch', wire.ChatItemKind.toolCall, 6, command: 'git fetch'),
          ],
          before: 'p3',
          lead: null,
        )
        ..pages[(1, 'p3')] = wire.ChatPage(
          items: [
            said(
              'status',
              wire.ChatItemKind.toolCall,
              4,
              command: 'git status',
            ),
          ],
          before: 'p4',
          lead: null,
        )
        ..heldPages.add((1, 'p4'));
      await ended.openRetryFix(tester, api);
      api.pages[(1, null)] = wire.ChatPage(
        items: [
          check,
          words,
          said(
            'cap',
            wire.ChatItemKind.userText,
            50,
            text: 'Cap the wait at a minute too.',
          ),
        ],
        before: 'older',
        lead: wire.ChatPageLead(yours: false, turnEnded: false, yourCalls: []),
      );

      await startOver(tester, api);
      await settle(tester);

      expect(bubbleOf(planned), findsOneWidget);
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, which begins at the reviewer's mail after a turn longer than the server scans and says nothing of where its turns stand, the agent's call and last words after it, and the page before it on its way, "
    "when its stream starts over, the agent's next words come meanwhile, and the newest page, from the call on, now says they are in the turn the mail started, "
    "then the agent's next words are the line its run rests on.",
    (tester) async {
      final check = said(
        'check',
        wire.ChatItemKind.toolCall,
        12,
        command: 'dart test',
      );
      final words = said(
        'limited',
        wire.ChatItemKind.assistantText,
        13,
        text: limited,
      );
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(
          items: [
            said('mail', wire.ChatItemKind.fromAgent, 10, text: reviewed),
            check,
            words,
          ],
          before: 'mail',
          lead: null,
        )
        ..heldPages.add((1, 'mail'));
      await ended.openRetryFix(tester, api);

      api.pages[(1, null)] = wire.ChatPage(
        items: [
          check,
          words,
          said(
            'formatted',
            wire.ChatItemKind.assistantText,
            14,
            text: 'The retry code is formatted.',
          ),
        ],
        before: 'check',
        lead: wire.ChatPageLead(yours: false, turnEnded: false, yourCalls: []),
      );
      await startOver(tester, api);
      await settle(tester);

      expect(lineOf('The retry code is formatted.'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, the agent's words, from a server that says nothing of the pages' turns, and the two pages before it read, each a call, the words drawn as yours once none told a turn's start, "
    "when its stream starts over, its newest page now ending with the reviewer's mail after those words, "
    "then the agent's words stay a bubble.",
    (tester) async {
      final words = said(
        'limited',
        wire.ChatItemKind.assistantText,
        13,
        text: limited,
      );
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(items: [words], before: 'limited')
        ..pages[(1, 'limited')] = wire.ChatPage(
          items: [
            said('fetch', wire.ChatItemKind.toolCall, 6, command: 'git fetch'),
          ],
          before: 'fetch',
        )
        ..pages[(1, 'fetch')] = wire.ChatPage(
          items: [
            said(
              'status',
              wire.ChatItemKind.toolCall,
              4,
              command: 'git status',
            ),
          ],
          before: 'status',
        )
        ..heldPages.add((1, 'status'));
      await ended.openRetryFix(tester, api);
      api.pages[(1, null)] = wire.ChatPage(
        items: [
          words,
          said('mail', wire.ChatItemKind.fromAgent, 20, text: reviewed),
        ],
        before: 'limited',
      );

      await startOver(tester, api);
      await settle(tester);

      expect(bubbleOf(limited), findsOneWidget);
    },
  );

  testWidgets(
    "Given Retry fix open, its newest page on its way inside a turn the reviewer's mail started on the page before it, from a server that says nothing of the page's turns, and the page before it held, "
    'when the newest page comes, '
    "then none of the turn's words shows.",
    (tester) async {
      final api = FakeApi()
        ..pages[(1, null)] = mailTurnNewest(lead: null)
        ..pages[(1, 'older')] = mailTurnStart
        ..heldPages.addAll({(1, null), (1, 'older')});
      await ended.openRetryFix(tester, api);

      await letCome(tester, api, before: null);

      expect(inThread(limited), findsNothing);
    },
  );

  testWidgets(
    "Given Retry fix's newest page, one run of the lines of a turn the reviewer's mail started, as its lead says, and the 23 pages before it more lines of that run, before the page with the mail, "
    'when the chat opens, '
    'then it reads the newest page and the 20 before it, no more.',
    (tester) async {
      final api = FakeApi();
      for (final MapEntry(key: before, value: page) in longer(
        runPages,
        cursor: 'p',
      ).entries) {
        api.pages[(1, before)] = page;
      }

      await ended.openRetryFix(tester, api);

      expect(pagesRead(api), [
        null,
        for (var page = 1; page <= 20; page++) 'p$page',
      ]);
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, one run of the lines of a turn the reviewer's mail started, as its lead says, the 20 pages before it read and more lines of that run, as are the three before that, "
    'when you open the run, '
    'then it reads the page before those it read, no more.',
    (tester) async {
      final api = FakeApi();
      for (final MapEntry(key: before, value: page) in longer(
        runPages,
        cursor: 'p',
      ).entries) {
        api.pages[(1, before)] = page;
      }
      await ended.openRetryFix(tester, api);
      final read = pagesRead(api).length;

      await tapLine(tester, limited);
      await settle(tester);

      expect(pagesRead(api).skip(read), ['p21']);
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, one run of the lines of a turn the reviewer's mail started, as its lead says, the page before it read and more lines of that run, "
    "when the agent's next words come, "
    'then it reads no page.',
    (tester) async {
      final api = FakeApi();
      for (final MapEntry(key: before, value: page) in runPages.entries) {
        api.pages[(1, before)] = page;
      }
      await ended.openRetryFix(tester, api);
      final read = pagesRead(api).length;

      await bring(
        tester,
        api,
        said(
          'formatted',
          wire.ChatItemKind.assistantText,
          50,
          text: 'The retry code is formatted.',
        ),
      );
      await settle(tester);

      expect(pagesRead(api).skip(read), isEmpty);
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, one run of the lines of a turn the reviewer's mail started, as its lead says, the 20 pages before it read and more lines of that run, as are the three before that, "
    'when your message comes from its terminal, '
    'then it reads the page before those it read, no more.',
    (tester) async {
      final api = FakeApi();
      for (final MapEntry(key: before, value: page) in longer(
        runPages,
        cursor: 'p',
      ).entries) {
        api.pages[(1, before)] = page;
      }
      await ended.openRetryFix(tester, api);
      final read = pagesRead(api).length;

      await bring(
        tester,
        api,
        said(
          'cap',
          wire.ChatItemKind.userText,
          50,
          text: 'Cap the wait at a minute too.',
        ),
      );
      await settle(tester);

      expect(pagesRead(api).skip(read), ['p21']);
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, one run of the lines of a turn the reviewer's mail started, as its lead says, the 20 pages before it read and more lines of that run, as are the three before that, "
    'when its stream says Claude deletes its history from Nov 18, '
    'then it reads the page before those it read, no more.',
    (tester) async {
      final api = FakeApi();
      for (final MapEntry(key: before, value: page) in longer(
        runPages,
        cursor: 'p',
      ).entries) {
        api.pages[(1, before)] = page;
      }
      await ended.openRetryFix(tester, api);
      final read = pagesRead(api).length;

      await expiresOn(tester, api, DateTime.utc(2026, 11, 18, 9, 40));
      await settle(tester);

      expect(pagesRead(api).skip(read), ['p21']);
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, more than the window holds of turns of yours under a folded run of a turn the reviewer's mail started, as its lead says, and the three pages before it more lines of that run, before the page with the mail, "
    'when you scroll up to its top, '
    "then it reads back through the run's pages to the chat's start.",
    (tester) async {
      final api = FakeApi();
      for (final MapEntry(key: before, value: page) in fullPages.entries) {
        api.pages[(1, before)] = page;
      }
      await ended.openRetryFix(tester, api);

      final position = threadScroll(tester);
      position.jumpTo(position.maxScrollExtent);
      await settle(tester);

      expect(pagesRead(api), [null, 'q1', 'q2', 'q3', 'q4']);
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, two turns of yours under a folded run of a turn the reviewer's mail started, as its lead says, in a window half a line taller than what it draws, the 20 pages before it read and more lines of that run, as are the three before that, before the page with the mail, "
    'when its stream says Claude deletes its history from Nov 18, '
    "then it reads back through the run's pages to the chat's start.",
    (tester) async {
      final api = FakeApi();
      for (final MapEntry(key: before, value: page) in longer(
        fullPages,
        cursor: 'q',
      ).entries) {
        api.pages[(1, before)] = page;
      }
      // Of the newest page, the run's last two calls and your first two
      // turns, whose window, as it fits them, is a desktop's (L122).
      api.pages[(1, null)] = fullPages[null]!.copyWith(
        items: fullPages[null]!.items.take(6).toList(),
      );
      await ended.openRetryFix(tester, api);
      await fitWindow(
        tester,
        room: tester.getSize(lineOf('dart test')).height / 2,
      );
      final read = pagesRead(api).length;

      await expiresOn(tester, api, DateTime.utc(2026, 11, 18, 9, 40));
      await settle(tester);

      expect(pagesRead(api).skip(read), ['q21', 'q22', 'q23', 'q24']);
    },
  );

  testWidgets(
    "Given Retry fix open at the top of more than the window holds of turns of yours under a folded run of a turn the reviewer's mail started, as its lead says, the page before it, more lines of that run, on its way, and the run opening as you click its line, "
    'when that page comes, '
    'then the page before it is asked for in the frame that draws it.',
    (tester) async {
      final api = FakeApi();
      for (final MapEntry(key: before, value: page) in fullPages.entries) {
        api.pages[(1, before)] = page;
      }
      api.heldPages.add((1, 'q1'));
      await ended.openRetryFix(tester, api);
      final position = threadScroll(tester);
      position.jumpTo(position.maxScrollExtent);
      await settle(tester);
      await tester.tap(inThread('dart test'));
      await tester.pump();

      api.letPageCome(1, before: 'q1');
      await tester.pump(midMotion);

      expect(pagesRead(api).last, 'q2');
    },
  );

  testWidgets(
    "Given Retry fix open on its newest page, one run of the lines of a turn the reviewer's mail started, as its lead says, the 20 pages before it read and more lines of that run, as more than a page of that run comes while the connection is down, "
    'when its stream starts over, '
    'then it reads the newest page and the page before it.',
    (tester) async {
      final api = FakeApi();
      for (final MapEntry(key: before, value: page) in longer(
        runPages,
        cursor: 'p',
      ).entries) {
        api.pages[(1, before)] = page;
      }
      await ended.openRetryFix(tester, api);
      api
        ..pages[(1, null)] = laterRun
        ..pages[(1, 'between')] = runPages[null]!;
      final read = pagesRead(api).length;

      await startOver(tester, api);
      await settle(tester);

      expect(pagesRead(api).skip(read), [null, 'between']);
    },
  );
}
