import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/shell/team.dart' show TeamButton;

import '../phone/team_test.dart' show sheetTextsOf;
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fake_api.dart';
import '../support/held_fixtures.dart';
import '../support/in_background.dart';
import '../support/opened_runs.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/retry_fix.dart';
import '../support/wire_fixtures.dart';
import 'background_command_test.dart' show stripTextsOf;
import 'list_order_test.dart' show rowTexts;

// What runs under an agent as the server tells it, from the wire to the window
// (A771 over S975's list and S976's streams; chat.md, *What runs under its
// agent*): its chat's foot, its row in Chats, its row in its team, and a run that
// ends while it's open. It's 15:01 on Friday 6 November 2026.

/// Retry fix's row in Chats, by its first line.
const _row = 'Retry fix · pebble_sync';

/// The subagent's line, by its task.
const _map = 'Map the review pane as built';

/// When what [HeldPage] draws began, as the server tells it.
DateTime _at(int hour, int minute) => HeldPage.at(hour, minute).toUtc();

/// The one that maps the pane, 15 seconds in, as the row lists it.
final _mapRun = subagentRun(
  'map',
  words: _map,
  since: HeldPage.map.since!.toUtc(),
);

/// Retry fix's row at rest, [runs] listed under its agent.
wire.ChatListRow _atRest(List<wire.BackgroundRun>? runs) => retryFixRow(
  status: statusOf(wire.AgentState.idle, word: 'done'),
).copyWith(atWork: false, background: runs);

/// Retry fix's member tester's row, at work since 14:56 at the call that started
/// the subagent that maps the pane, [runs] listed under it. It names [command],
/// since 14:58, as the newest that runs, none where it's null, and its agent says
/// it is on [status].
wire.ChatListRow _testerAtCall({
  required List<wire.BackgroundRun> runs,
  required String? command,
  required String? status,
}) =>
    retryFixRow(
      name: null,
      status: statusOf(wire.AgentState.working, message: status),
      runningCommand: command,
      runningSince: _at(14, 58),
      runningCommandCode: command == null ? null : false,
    ).copyWith(
      chatId: 3,
      agentId: 't9',
      memberName: 'tester',
      coordinatorChatId: 1,
      atWork: true,
      turnOpen: true,
      background: runs,
      step: wire.ChatStep(
        kind: wire.ChatStepKind.call,
        text: _map,
        runId: 'map',
        since: _at(14, 56),
        item: wire.ChatItem(
          id: 'starts-map',
          at: _at(14, 56),
          kind: wire.ChatItemKind.toolCall,
          toolName: 'Agent',
          toolSummary: _map,
          toolSummaryCode: false,
          toolCallId: 'starts-map',
          running: true,
          truncated: false,
          queued: false,
        ),
      ),
    );

/// The server gives Retry fix [member], its team's tester.
Future<void> _joins(
  WidgetTester tester,
  FakeApi api,
  wire.ChatListRow member,
) async {
  api.lists.last.add(
    wire.ChatListEvent(kind: wire.ChatListEventKind.added, row: member),
  );
  await _rowMoves(
    tester,
    api,
    _atRest(
      const [],
    ).copyWith(members: [wire.TeamMember(chatId: 3, name: 'tester')]),
  );
}

/// Opens Retry fix's team's strip, on the phone its sheet.
Future<void> _openTeam(WidgetTester tester) async {
  await tester.tap(find.byType(TeamButton));
  await letHeld(tester);
}

/// Opens Retry fix on the desktop, or [onPhone], its agent at rest with nothing
/// under it, where it's 15:01 throughout, its row listing [runs], none on an older
/// server.
Future<void> _open(
  WidgetTester tester,
  FakeApi api, {
  List<wire.BackgroundRun>? runs = const [],
  bool onPhone = false,
}) {
  (onPhone ? setPhoneDrawingSize : setDesktopDrawingSize)(tester);
  return openRetryFix(
    tester,
    api,
    clock: Clock.fixed(HeldPage.drawnAt),
    row: _atRest(runs),
  );
}

/// The server lists Retry fix's row anew, as [row].
Future<void> _rowMoves(
  WidgetTester tester,
  FakeApi api,
  wire.ChatListRow row,
) async {
  api.lists.last.add(
    wire.ChatListEvent(kind: wire.ChatListEventKind.changed, row: row),
  );
  await letHeld(tester);
}

/// The server tells [event] of the open run of `map`'s.
Future<void> _runMoves(
  WidgetTester tester,
  FakeApi api,
  wire.SubagentEvent event,
) async {
  api.subagentWatched[(1, 'map')]!.last.add(event);
  await letHeld(tester);
}

/// `map`'s run as the server tells it, [tokens] used, until its [end].
wire.SubagentRun _mapTold({required int tokens, wire.RunEnd? end}) =>
    wire.SubagentRun(
      id: 'map',
      words: _map,
      agentType: 'Explore',
      since: HeldPage.map.since!.toUtc(),
      tokens: tokens,
      end: end,
      record: wire.RunRecord.live,
    );

void main() {
  testWidgets(
    'Given Retry fix open, its agent at rest, '
    'when the server lists eight commands left running under it, '
    'then its foot and its row in Chats say 8 commands running (held/p1 A).',
    (tester) async {
      final api = FakeApi();
      await _open(tester, api);

      await _rowMoves(
        tester,
        api,
        _atRest([
          for (var n = 1; n <= 8; n++)
            commandRun('command-$n', words: 'Watch $n', since: _at(11, n)),
        ]),
      );

      expect(footReads(tester), ['8 commands running']);
      expect(rowTexts(tester, _row).last, '8 commands running');
    },
  );

  testWidgets(
    'Given Retry fix open, its agent at rest, '
    'when the server tells it at work for 4 minutes 12, at the call that started the second of its two subagents, a command left running beside them, and what each subagent used, '
    'then its foot says 2 subagents at work over the line of each, with its tokens and its time, then the command (held/p2 A).',
    (tester) async {
      final api = FakeApi();
      final styles = HeldPage.styles;
      await _open(tester, api);

      await _rowMoves(
        tester,
        api,
        retryFixRow(status: statusOf(wire.AgentState.working)).copyWith(
          atWork: true,
          turnOpen: true,
          turnSince: HeldPage.drawnAt
              .subtract(const Duration(minutes: 4, seconds: 12))
              .toUtc(),
          step: wire.ChatStep(
            kind: wire.ChatStepKind.call,
            runId: 'styles',
            text: styles.words,
            item: wire.ChatItem(
              id: 'starts-styles',
              at: styles.since!.toUtc(),
              kind: wire.ChatItemKind.toolCall,
              toolName: 'Agent',
              toolSummary: styles.words,
              toolSummaryCode: false,
              toolCallId: 'starts-styles',
              running: true,
              truncated: false,
              queued: false,
            ),
          ),
          background: [
            _mapRun,
            subagentRun(
              'styles',
              words: styles.words,
              since: styles.since!.toUtc(),
            ),
            commandRun(
              'serve',
              words: 'Serve the page as I draw it',
              since: _at(14, 58),
            ),
          ],
        ),
      );
      api.subagentsWatched[1]!.last.add(
        wire.SubagentsNow(
          subagents: [
            wire.SubagentAt(id: 'map', tokens: 36600),
            wire.SubagentAt(id: 'styles', tokens: 33500),
          ],
        ),
      );
      await letHeld(tester);

      expect(footReads(tester), [
        '2 subagents at work',
        '4:12',
        'Explore',
        _map,
        '36.6k · 15 s',
        'Explore',
        "Extract the viewer's styles",
        '33.5k · 14 s',
        'Serve the page as I draw it',
        ' · since 14:58',
      ]);
    },
  );

  group(
    "Given Retry fix's tester at work since 14:56 at the call that started its one subagent, Map the review pane as built, its row naming Serve the page as I draw it as the newest that runs, all as the server tells it,",
    () {
      late wire.ChatListRow member;

      setUp(() {
        member = _testerAtCall(
          runs: [
            subagentRun('map', words: _map, since: _at(14, 56)),
            commandRun(
              'serve',
              words: 'Serve the page as I draw it',
              since: _at(14, 58),
            ),
          ],
          command: 'Serve the page as I draw it',
          status: null,
        );
      });

      testWidgets(
        "when Retry fix's strip opens, "
        "then the tester's row says its call's own words, and the 5 minutes it has run (held/p2 A).",
        (tester) async {
          final api = FakeApi();
          await _open(tester, api);
          await _joins(tester, api, member);

          await _openTeam(tester);

          expect(stripTextsOf(tester, 'tester').sublist(2), [
            'working',
            'Map the review pane as built · 5 min',
          ]);
        },
      );

      testWidgets("when Retry fix's team sheet opens on the phone, "
          "then the tester's row says the same words (held/p2 A).", (
        tester,
      ) async {
        final api = FakeApi();
        await _open(tester, api, onPhone: true);
        await _joins(tester, api, member);

        await _openTeam(tester);

        expect(sheetTextsOf(tester, 'tester').sublist(2), [
          'working',
          'Map the review pane as built · 5 min',
        ]);
      });
    },
  );

  testWidgets(
    "Given Retry fix's tester at work since 14:56 at the call that started its one subagent, Map the review pane as built, its row naming nothing that runs, its agent saying Reading the brief, all as the server tells it, "
    "when Retry fix's strip opens, "
    "then the tester's row says its call's own words, and the 5 minutes it has run (held/p2 A).",
    (tester) async {
      final api = FakeApi();
      await _open(tester, api);
      await _joins(
        tester,
        api,
        _testerAtCall(
          runs: [subagentRun('map', words: _map, since: _at(14, 56))],
          command: null,
          status: 'Reading the brief',
        ),
      );

      await _openTeam(tester);

      expect(stripTextsOf(tester, 'tester').sublist(2), [
        'working',
        'Map the review pane as built · 5 min',
      ]);
    },
  );

  group(
    "Given Retry fix at rest with a subagent at work for 15 seconds, its run open beside the chat, all as the server tells it,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi();
      });

      Future<void> openRun(WidgetTester tester) async {
        await _open(tester, api);
        await _rowMoves(tester, api, _atRest([_mapRun]));
        await clickLine(tester, _map);
        await _runMoves(
          tester,
          api,
          wire.SubagentEvent(
            run: _mapTold(tokens: 36600),
            page: wire.ChatPage(
              items: [
                itemOfKind(
                  wire.ChatItemKind.assistantText,
                  text: OpenedRuns.soFar,
                ),
              ],
            ),
          ),
        );
      }

      testWidgets(
        'when it ends at 15:01 and the row lists it no more, '
        'then its line goes from the foot, and its run stays, saying Done at 15:01, its tokens and the 15 seconds it took.',
        (tester) async {
          await openRun(tester);

          await _rowMoves(tester, api, _atRest(const []));
          await _runMoves(
            tester,
            api,
            wire.SubagentEvent(
              run: _mapTold(
                tokens: 58200,
                end: wire.RunEnd(
                  how: wire.RunEnding.done,
                  at: HeldPage.drawnAt.toUtc(),
                ),
              ),
            ),
          );

          expect(footReads(tester), isEmpty);
          expect(inRun(OpenedRuns.soFar), findsOneWidget);
          expect(runLineReads(tester), ['Done at 15:01', '58.2k · 15 s']);
        },
      );

      testWidgets(
        "when it ends and the server tells neither how nor when, as of one from before its update, "
        'then its run says Ended, with its tokens and no time.',
        (tester) async {
          await openRun(tester);

          await _rowMoves(tester, api, _atRest(const []));
          await _runMoves(
            tester,
            api,
            wire.SubagentEvent(
              run: _mapTold(
                tokens: 58200,
                end: wire.RunEnd(how: wire.RunEnding.unknown),
              ),
            ),
          );

          expect(runLineReads(tester), ['Ended', '58.2k']);
        },
      );
    },
  );

  testWidgets(
    'Given Retry fix open, its agent at rest, on a server that knows neither the list nor the streams, '
    'when the server says that dart test is left running since 14:19 and you click the line at its foot, '
    'then the line says dart test, since 14:19, and no list opens.',
    (tester) async {
      final api = FakeApi()..lacks.add('chat.watchSubagents');

      await _open(tester, api, runs: null);

      await _rowMoves(
        tester,
        api,
        _atRest(null).copyWith(
          runningCommand: 'dart test',
          runningSince: _at(14, 19),
          runningCommandCode: true,
        ),
      );
      await clickLine(tester, 'dart test');

      expect(footReads(tester), ['dart test', ' · since 14:19']);
      expect(heldPanel, findsNothing);
    },
  );
}
