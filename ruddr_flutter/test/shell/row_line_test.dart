import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart' show chatOf;

import '../backend/bring_in_wire_test.dart' show designPagesOnTheWire, showOver;
import '../backend/server_backend_test.dart' show backendOver, snapshotOf;
import '../support/app.dart';
import '../support/bring_in.dart' show letBringInCome;
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fake_api.dart';
import '../support/focus.dart' show rowReads;
import '../support/wire_fixtures.dart';
import 'bring_in_test.dart' show bringInRow, railRowOf;

// A chat's row at rest names its line as the server decides it (A264;
// S380; shell.md, *Changed by Quiet chats*): the newest of your words and
// the agent's, never a failure's, and Ruddr's limit, wait, switch and lost
// connection lines, each in its thread's own words; a server before S380
// keeps the row's line as it was.

/// Claude's own words of its weekly limit, which a server before S380
/// names on the row.
const limitWords = "You've hit your weekly limit · resets Dec 14, 9am";

/// Retry fix's row as the server lists it at rest, its last words
/// [lastWords], at 15:20, and its line [line].
wire.ChatListRow retryFixAtRest({
  required String lastWords,
  wire.ChatItem? line,
}) => retryFixRow(
  status: statusOf(wire.AgentState.idle),
  latestMessageAt: DateTime.utc(2026, 11, 6, 15, 20),
).copyWith(latestMessage: lastWords, line: line);

/// A line of a chat's thread, of [kind], at [at], with what it says.
wire.ChatItem lineOf(
  wire.ChatItemKind kind,
  DateTime at, {
  String? text,
  String? stateBlock,
  wire.SubscriptionLine? subscription,
  wire.LostConnectionLine? lostConnection,
}) => wire.ChatItem(
  id: 'line-${kind.name}',
  kind: kind,
  text: text,
  truncated: false,
  running: false,
  queued: false,
  at: at,
  stateBlock: stateBlock,
  subscriptionLine: subscription,
  lostConnection: lostConnection,
);

/// Starts the app in a desktop window over [api]'s server, which lists
/// [row] alone, and lets its row come; at [at] when given.
Future<void> showRow(
  WidgetTester tester,
  FakeApi api,
  wire.ChatListRow row, {
  DateTime? at,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backendOver(api),
    frame: FakeFrame(),
    clock: drawingClock(at),
  );
  api.send(snapshotOf([row]));
  await tester.pump();
  await tester.pump();
}

/// Lists [row] again, as the server's change to it, and lets it come.
Future<void> listAgain(
  WidgetTester tester,
  FakeApi api,
  wire.ChatListRow row,
) async {
  api.send(wire.ChatListEvent(kind: wire.ChatListEventKind.changed, row: row));
  await tester.pump();
  await tester.pump();
}

/// The words of the rail's row of the chat named [name], its name and time
/// among them.
List<String> rowWords(WidgetTester tester, String name) => [
  for (final text in tester.widgetList<RichText>(
    find.descendant(of: railRowOf(name), matching: find.byType(RichText)),
  ))
    text.text.toPlainText(),
];

void main() {
  group(
    "Given Retry fix at rest on Ruddr's line of Claude's usage limit on Main's week,",
    () {
      late FakeApi api;

      setUp(() => api = FakeApi());

      testWidgets(
        "when the server lists its switch to Second, on Opus at high, and after it a call of Claude's and its turn's end, "
        "then its row reads Switched session to Second subscription · Opus, high, not the limit's line (S380).",
        (tester) async {
          await showRow(
            tester,
            api,
            retryFixAtRest(
              lastWords: limitWords,
              line: lineOf(
                wire.ChatItemKind.limitReached,
                DateTime.utc(2026, 11, 6, 15, 20),
                subscription: wire.SubscriptionLine(
                  subscription: 'Main',
                  window: wire.UsageWindowKind.week,
                ),
              ),
            ),
          );

          final switched = lineOf(
            wire.ChatItemKind.switchedSubscription,
            DateTime.utc(2026, 11, 6, 15, 21),
            subscription: wire.SubscriptionLine(
              subscription: 'Second',
              runsOn: wire.RunsOn(model: 'Opus', effort: 'high'),
            ),
          );
          await listAgain(
            tester,
            api,
            retryFixRow(
              status: statusOf(wire.AgentState.working),
              latestMessageAt: DateTime.utc(2026, 11, 6, 15, 20),
              runningCommand: 'flutter test test/retry_test.dart',
              runningSince: DateTime.utc(2026, 11, 6, 15, 22),
            ).copyWith(latestMessage: limitWords, line: switched),
          );
          await listAgain(
            tester,
            api,
            retryFixAtRest(lastWords: limitWords, line: switched),
          );

          expect(
            rowWords(tester, 'Retry fix'),
            allOf(
              contains('Switched session to Second subscription · Opus, high'),
              isNot(
                contains("Claude's usage limit ran out on Main · its week"),
              ),
            ),
          );
        },
      );

      testWidgets(
        "when the server lists its switch to Second, and after it Claude's words, "
        'then its row reads those words (S380).',
        (tester) async {
          await showRow(
            tester,
            api,
            retryFixAtRest(
              lastWords: limitWords,
              line: lineOf(
                wire.ChatItemKind.limitReached,
                DateTime.utc(2026, 11, 6, 15, 20),
                subscription: wire.SubscriptionLine(
                  subscription: 'Main',
                  window: wire.UsageWindowKind.week,
                ),
              ),
            ),
          );

          await listAgain(
            tester,
            api,
            retryFixAtRest(
              lastWords: limitWords,
              line: lineOf(
                wire.ChatItemKind.switchedSubscription,
                DateTime.utc(2026, 11, 6, 15, 21),
                subscription: wire.SubscriptionLine(subscription: 'Second'),
              ),
            ),
          );
          await listAgain(
            tester,
            api,
            retryFixAtRest(
              lastWords: 'Back on Second: the retry test passes now.',
              line: lineOf(
                wire.ChatItemKind.assistantText,
                DateTime.utc(2026, 11, 6, 15, 24),
                text: 'Back on Second: the retry test passes now.',
              ),
            ),
          );

          expect(
            rowWords(tester, 'Retry fix'),
            contains('Back on Second: the retry test passes now.'),
          );
        },
      );
    },
  );

  group(
    "Given Retry fix at rest, its last words Claude's of its weekly limit, listed with no line,",
    () {
      late FakeApi api;

      setUp(() => api = FakeApi());

      testWidgets(
        "when the server lists it with Ruddr's line of that limit, on Main's week, resetting tomorrow at 09:00, "
        "then its row reads Claude's usage limit ran out on Main · its week · resets Sat 09:00, not Claude's words (S380).",
        (tester) async {
          await showRow(
            tester,
            api,
            retryFixAtRest(lastWords: limitWords),
            at: DateTime(2026, 11, 6, 14, 31),
          );

          await listAgain(
            tester,
            api,
            retryFixAtRest(
              lastWords: limitWords,
              line: lineOf(
                wire.ChatItemKind.limitReached,
                DateTime.utc(2026, 11, 6, 15, 20),
                subscription: wire.SubscriptionLine(
                  subscription: 'Main',
                  window: wire.UsageWindowKind.week,
                  resetsAt: DateTime(2026, 11, 7, 9),
                ),
              ),
            ),
          );

          expect(
            rowWords(tester, 'Retry fix'),
            allOf(
              contains(
                "Claude's usage limit ran out on Main · its week · resets Sat 09:00",
              ),
              isNot(contains(limitWords)),
            ),
          );
        },
      );

      testWidgets(
        "when the server lists it with Ruddr's recorded wait for Second's 5 hours, resuming at 19:01, "
        "then its row reads Waits for Second's 5 hours · resumes at 19:01 (S380).",
        (tester) async {
          await showRow(tester, api, retryFixAtRest(lastWords: limitWords));

          await listAgain(
            tester,
            api,
            retryFixAtRest(
              lastWords: limitWords,
              line: lineOf(
                wire.ChatItemKind.limitWait,
                DateTime(2026, 11, 6, 15, 20),
                subscription: wire.SubscriptionLine(
                  subscription: 'Second',
                  window: wire.UsageWindowKind.fiveHours,
                  waitsFor: wire.LimitWait.itsReset,
                  goesOnAt: DateTime(2026, 11, 6, 19, 1),
                ),
              ),
            ),
          );

          expect(
            rowWords(tester, 'Retry fix'),
            contains("Waits for Second's 5 hours · resumes at 19:01"),
          );
        },
      );

      testWidgets(
        'when the server lists it with its headline, Backoff is ready for review, as its line, '
        'then its row reads that headline (S380).',
        (tester) async {
          await showRow(tester, api, retryFixAtRest(lastWords: limitWords));

          await listAgain(
            tester,
            api,
            retryFixAtRest(
              lastWords: limitWords,
              line: lineOf(
                wire.ChatItemKind.stateUpdated,
                DateTime.utc(2026, 11, 6, 15, 21),
                text: 'Backoff is ready for review.',
                stateBlock: 'now',
              ),
            ),
          );

          expect(
            rowWords(tester, 'Retry fix'),
            contains('Backoff is ready for review.'),
          );
        },
      );

      testWidgets(
        'when the server lists it with your words, Please rerun the retry test, as its line, '
        'then its row reads your words (S380).',
        (tester) async {
          await showRow(tester, api, retryFixAtRest(lastWords: limitWords));

          await listAgain(
            tester,
            api,
            retryFixAtRest(
              lastWords: 'Please rerun the retry test.',
              line: lineOf(
                wire.ChatItemKind.userText,
                DateTime.utc(2026, 11, 6, 15, 21),
                text: 'Please rerun the retry test.',
              ),
            ),
          );

          expect(
            rowWords(tester, 'Retry fix'),
            contains('Please rerun the retry test.'),
          );
        },
      );

      testWidgets('when a server before S380 lists it again, with no line, '
          "then its row still reads Claude's words, as before.", (
        tester,
      ) async {
        await showRow(tester, api, retryFixAtRest(lastWords: limitWords));

        await listAgain(tester, api, retryFixAtRest(lastWords: limitWords));

        expect(rowWords(tester, 'Retry fix'), contains(limitWords));
      });
    },
  );

  testWidgets(
    "Given Retry fix at rest, its last words Claude's of a lost connection, listed with no line, "
    "when the server lists it with that connection's run, since 03:31 with 5 tries, as its line, "
    "then its row reads Lost connection at 03:31 · 5 tries, not Claude's words (S380).",
    (tester) async {
      final api = FakeApi();
      await showRow(
        tester,
        api,
        retryFixAtRest(lastWords: 'API Error: Connection error.'),
      );

      await listAgain(
        tester,
        api,
        retryFixAtRest(
          lastWords: 'API Error: Connection error.',
          line: lineOf(
            wire.ChatItemKind.lostConnection,
            DateTime(2026, 11, 6, 3, 31),
            lostConnection: wire.LostConnectionLine(
              cause: wire.InterruptionCause.connection,
              since: DateTime(2026, 11, 6, 3, 31),
              tries: 5,
              words: 'API Error: Connection error.',
            ),
          ),
        ),
      );

      expect(
        rowWords(tester, 'Retry fix'),
        allOf(
          contains('Lost connection at 03:31 · 5 tries'),
          isNot(contains('API Error: Connection error.')),
        ),
      );
    },
  );

  testWidgets(
    "Given Retry fix at rest at 14:31, on Ruddr's line of Claude's limit on Main's week, resetting tomorrow at 09:00, "
    'when midnight passes, '
    'then its row reads its reset as today, resets 09:00, as its thread does.',
    (tester) async {
      await showRow(
        tester,
        FakeApi(),
        retryFixAtRest(
          lastWords: limitWords,
          line: lineOf(
            wire.ChatItemKind.limitReached,
            DateTime.utc(2026, 11, 6, 15, 20),
            subscription: wire.SubscriptionLine(
              subscription: 'Main',
              window: wire.UsageWindowKind.week,
              resetsAt: DateTime(2026, 11, 7, 9),
            ),
          ),
        ),
        at: DateTime(2026, 11, 6, 14, 31),
      );

      await tester.pump(const Duration(hours: 9, minutes: 30));
      await tester.pump();

      expect(
        rowWords(tester, 'Retry fix'),
        contains(
          "Claude's usage limit ran out on Main · its week · resets 09:00",
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages just brought in from herdr, at rest with no message yet, '
    "when the server lists Ruddr's switch to Second as its line, "
    'then its row reads Switched session to Second subscription, not where it came in from (S380).',
    (tester) async {
      final api = FakeApi()
        ..foundRepositories = [
          wire.FoundRepository(
            name: 'kestrel',
            folder: '~/code/kestrel',
            agents: [designPagesOnTheWire()],
          ),
        ];
      await showOver(tester, api);
      await bringInRow(tester, 'Design pages');
      final designPages = retryFixRow(
        name: 'Design pages',
        status: statusOf(wire.AgentState.idle),
      ).copyWith(chatId: 21, latestMessage: null, latestMessageAt: null);
      api.send(snapshotOf([designPages]));
      await letBringInCome(tester);

      api.send(
        wire.ChatListEvent(
          kind: wire.ChatListEventKind.changed,
          row: designPages.copyWith(
            line: lineOf(
              wire.ChatItemKind.switchedSubscription,
              DateTime.utc(2026, 11, 6, 15, 21),
              subscription: wire.SubscriptionLine(subscription: 'Second'),
            ),
          ),
        ),
      );
      await letBringInCome(tester);

      expect(
        rowWords(tester, 'Design pages'),
        allOf(
          contains('Switched session to Second subscription'),
          isNot(contains('Came in from herdr')),
        ),
      );
    },
  );

  test(
    "Given Retry fix's row whose line is Claude's words at 15:24, after its headline at 15:22, "
    'when the app maps it, '
    "then its latest is those words, written at 15:24, which a thread's news must pass (L187).",
    () {
      final chat = chatOf(
        retryFixAtRest(
          lastWords: 'Back on Second: the retry test passes now.',
          line: lineOf(
            wire.ChatItemKind.assistantText,
            DateTime.utc(2026, 11, 6, 15, 24),
            text: 'Back on Second: the retry test passes now.',
          ),
        ).copyWith(
          headline: 'Retry fix: the backoff lands',
          headlineAt: DateTime.utc(2026, 11, 6, 15, 22),
        ),
      );

      expect(
        (latest: chat.latest, at: chat.latestWrittenAt),
        (
          latest: 'Back on Second: the retry test passes now.',
          at: DateTime.utc(2026, 11, 6, 15, 24),
        ),
      );
    },
  );

  testWidgets(
    "Given a server that says none of a message's words where it's a picture alone, "
    'when it lists Retry fix, your message of one picture its line, '
    "then Retry fix's row reads Picture (L682).",
    (tester) async {
      await showRow(
        tester,
        FakeApi(),
        retryFixAtRest(
          lastWords: '',
          line: lineOf(
            wire.ChatItemKind.userText,
            DateTime.utc(2026, 11, 6, 15, 20),
            text: '',
          ).copyWith(images: ['20261106T152000.000Z-harbor.png']),
        ),
      );

      expect(rowReads(tester, 'Retry fix').line, 'Picture');
    },
  );
}
