import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/server_api.dart' show ClientApi;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/background_opened.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/history_wait.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/local_servers.dart';
import 'server_backend_test.dart' show backendOver;

// What runs under a chat's agent on the wire (A766 over S976): where each of its
// subagents is, a subagent's run, a page of it and a Find in it, the call that
// started one, and a command with what it printed.

/// Review drawings' id on the server, its subagent's and its command's.
const _drawings = 42;
const _map = 'map';
const _watch = 'machines';

final _started = DateTime.utc(2026, 11, 6, 15);
final _ended = DateTime.utc(2026, 11, 6, 15, 1);

/// An item of [kind] by [id], of the call [callId].
wire.ChatItem _item(
  String id,
  wire.ChatItemKind kind, {
  String? text,
  String? callId,
  wire.CallRun? ran,
  bool? encrypted,
}) => wire.ChatItem(
  id: id,
  kind: kind,
  at: _started,
  text: text,
  truncated: false,
  running: kind == wire.ChatItemKind.toolCall,
  queued: false,
  toolName: kind == wire.ChatItemKind.toolCall ? 'Agent' : null,
  toolCallId: callId,
  fromChatId: kind == wire.ChatItemKind.fromAgent ? _drawings : null,
  ran: ran,
  encrypted: encrypted,
);

/// Whether [watch], which has told what it had, ends or fails within ten seconds.
Future<bool> _ends(StreamIterator<Object> watch) => watch
    .moveNext()
    .then((told) => !told, onError: (Object _) => true)
    .timeout(const Duration(seconds: 10), onTimeout: () => false);

void main() {
  group("Given the app watching where Review drawings' subagents are,", () {
    late FakeApi api;
    late Heard<SubagentsNow> heard;

    setUp(() async {
      api = FakeApi();
      heard = Heard(backendOver(api).watchSubagents(const ChatId(_drawings)));
      await pumpEventQueue();
    });

    test(
      'when the server tells of one at work, one whose agent tells nothing of it and one that ended, '
      'then the app has the first alone at work, at its step and its tokens.',
      () async {
        api.subagentsWatched[_drawings]!.single.add(
          wire.SubagentsNow(
            subagents: [
              wire.SubagentAt(
                id: _map,
                step: wire.ChatStep(
                  kind: wire.ChatStepKind.words,
                  text: 'Reading the seventh',
                ),
                tokens: 18400,
              ),
              wire.SubagentAt(id: 'quiet'),
              wire.SubagentAt(
                id: 'styles',
                tokens: 9000,
                end: wire.RunEnd(how: wire.RunEnding.done, at: _ended),
              ),
            ],
          ),
        );
        await pumpEventQueue();

        expect(heard.said.single.at, {
          _map: (step: const StepWords('Reading the seventh'), tokens: 18400),
        });
      },
    );

    test(
      'when the server tells of one that ended, started twice, '
      'then the app has how it ended by the call that started it last.',
      () async {
        api.subagentsWatched[_drawings]!.single.add(
          wire.SubagentsNow(
            subagents: [
              wire.SubagentAt(
                id: _map,
                call: 'c-2',
                tokens: 21000,
                end: wire.RunEnd(how: wire.RunEnding.done, at: _ended),
                took: const Duration(minutes: 1),
              ),
            ],
          ),
        );
        await pumpEventQueue();

        expect(heard.said.single.at, isEmpty);
        expect(heard.said.single.ended, {
          'c-2': CallRun(
            _map,
            end: RunEnd(RunEnding.done, at: _ended),
            tokens: 21000,
            took: const Duration(minutes: 1),
          ),
        });
      },
    );
  });

  test("Given a server from before a subagent's step was read, "
      "when the app watches where Review drawings' subagents are, "
      'then nothing is told, and nothing fails.', () async {
    final api = FakeApi()..lacks.add('chat.watchSubagents');
    final failed = <Object>[];

    final watching = backendOver(
      api,
    ).watchSubagents(const ChatId(_drawings)).listen(null, onError: failed.add);
    addTearDown(watching.cancel);
    await pumpEventQueue();

    expect(failed, isEmpty);
  });

  group("Given the app with the run of Review drawings' subagent open,", () {
    late FakeApi api;
    late Heard<SubagentRunChange> heard;

    setUp(() async {
      api = FakeApi();
      heard = Heard(
        backendOver(api).watchSubagentRun(const ChatId(_drawings), _map),
      );
      await pumpEventQueue();
    });

    test('when the server says what the run is, once it failed, '
        "then the app has every field of it the server's.", () async {
      api.subagentWatched[(_drawings, _map)]!.single.add(
        wire.SubagentEvent(
          run: wire.SubagentRun(
            id: _map,
            words: 'Map the review pane as built',
            agentType: 'Explore',
            model: 'Haiku 5.5',
            startedBy: 'styles',
            since: _started,
            tokens: 21000,
            end: wire.RunEnd(
              how: wire.RunEnding.failed,
              at: _ended,
              why: 'The folder is gone.',
            ),
            record: wire.RunRecord.live,
          ),
        ),
      );
      await pumpEventQueue();

      expect(
        (heard.said.single as SubagentRunTold).run,
        SubagentRun(
          Subagent(
            id: _map,
            words: 'Map the review pane as built',
            type: 'Explore',
            model: 'Haiku 5.5',
            startedBy: 'styles',
            since: _started,
          ),
          at: (step: null, tokens: 21000),
          end: RunEnd(RunEnding.failed, at: _ended, why: 'The folder is gone.'),
        ),
      );
    });

    test('when its newest page begins with what it was asked, encrypted, '
        'then the app has that message so, with no words.', () async {
      api.subagentWatched[(_drawings, _map)]!.single.add(
        wire.SubagentEvent(
          page: wire.ChatPage(
            items: [
              _item(
                'asked',
                wire.ChatItemKind.fromAgent,
                text: '',
                encrypted: true,
              ),
              _item(
                'found',
                wire.ChatItemKind.assistantText,
                text: 'Found it.',
              ),
            ],
          ),
        ),
      );
      await pumpEventQueue();

      final page = (heard.said.single as SubagentRunPage).page;
      final asked = page.items.first as FromAgent;
      expect(asked.encrypted, isTrue);
      expect(asked.text, isEmpty);
      expect(asked.chat, const ChatId(_drawings));
      expect((page.items.last as AgentMessage).text, 'Found it.');
    });

    test('when a message comes in it, then its turn ends, '
        'then the app has the message, and nothing more.', () async {
      api.subagentWatched[(_drawings, _map)]!.single
        ..add(
          wire.SubagentEvent(
            event: wire.ChatEvent(
              kind: wire.ChatEventKind.items,
              items: [
                _item(
                  'found',
                  wire.ChatItemKind.assistantText,
                  text: 'Found it.',
                ),
              ],
            ),
          ),
        )
        ..add(
          wire.SubagentEvent(
            event: wire.ChatEvent(kind: wire.ChatEventKind.turnFinished),
          ),
        );
      await pumpEventQueue();

      final change = (heard.said.single as SubagentRunMoved).change;
      expect((change.items.single as AgentMessage).text, 'Found it.');
    });
  });

  group("Given a window that opens the run of Review drawings' subagent,", () {
    late FakeApi api;
    late ProviderContainer window;
    const run = (chat: ChatId(_drawings), id: _map);

    setUp(() async {
      api = FakeApi();
      window = ProviderContainer(
        overrides: [backendProvider.overrideWithValue(backendOver(api))],
      );
      addTearDown(window.dispose);
      window.listen(runThreadProvider(run), (_, _) {});
      await pumpEventQueue();
    });

    test("when the server says alone that its file is gone, "
        'then its thread reads nothing, and has nothing.', () async {
      final reading = window.read(runThreadProvider(run));

      api.subagentWatched[(_drawings, _map)]!.single.add(
        wire.SubagentEvent(
          run: wire.SubagentRun(id: _map, record: wire.RunRecord.gone),
        ),
      );
      await pumpEventQueue();

      final thread = window.read(runThreadProvider(run));
      expect(historyWaitOf(reading, readsOlder: false), HistoryWait.reading);
      expect(historyWaitOf(thread, readsOlder: false), isNull);
      expect(thread.items, isEmpty);
    });

    test("when the server says alone that it can't be read yet, "
        'then its thread reads nothing, and has nothing.', () async {
      final reading = window.read(runThreadProvider(run));

      api.subagentWatched[(_drawings, _map)]!.single.add(
        wire.SubagentEvent(
          run: wire.SubagentRun(id: _map, record: wire.RunRecord.unread),
        ),
      );
      await pumpEventQueue();

      final thread = window.read(runThreadProvider(run));
      expect(historyWaitOf(reading, readsOlder: false), HistoryWait.reading);
      expect(historyWaitOf(thread, readsOlder: false), isNull);
      expect(thread.items, isEmpty);
    });

    test('when the server says what it is, its page still to come, '
        'then its thread goes on reading.', () async {
      api.subagentWatched[(_drawings, _map)]!.single.add(
        wire.SubagentEvent(
          run: wire.SubagentRun(id: _map, record: wire.RunRecord.live),
        ),
      );
      await pumpEventQueue();

      final thread = window.read(runThreadProvider(run));
      expect(historyWaitOf(thread, readsOlder: false), HistoryWait.reading);
    });
  });

  test("Given Review drawings' subagent's run, longer than a page, "
      'when the app asks for the page before the one it has, '
      "then it gets that run's, by its cursor.", () async {
    final api = FakeApi();
    api.subagentPages[(_map, 'c-40')] = wire.ChatPage(
      items: [
        _item('first', wire.ChatItemKind.assistantText, text: 'It begins.'),
      ],
      before: 'c-20',
    );

    final page = await backendOver(
      api,
    ).subagentRunPage(const ChatId(_drawings), _map, 'c-40');

    expect((page.items.single as AgentMessage).text, 'It begins.');
    expect(page.before, 'c-20');
  });

  test(
    "Given Review drawings' subagent's run, "
    'when the app looks for words in it, '
    'then the server is asked for them in that run, as you typed them.',
    () async {
      final api = FakeApi();

      final finds = backendOver(api)
          .findInSubagentRun(const ChatId(_drawings), _map, 'the pane')
          .listen(null);
      addTearDown(finds.cancel);
      await pumpEventQueue();

      expect(api.calls, [
        ['findSubagent', _drawings, _map, 'the pane'],
      ]);
    },
  );

  test("Given a page with a subagent's call, whose result alone names it, "
      'when the app draws it, '
      'then the call opens that run, and says how it ended.', () {
    final drawn = pageOf(
      wire.ChatPage(
        items: [
          _item('call', wire.ChatItemKind.toolCall, callId: 'c-1'),
          _item(
            'result',
            wire.ChatItemKind.toolResult,
            callId: 'c-1',
            ran: wire.CallRun(
              id: _map,
              agentType: 'Explore',
              end: wire.RunEnd(how: wire.RunEnding.done, at: _ended),
              tokens: 21000,
              took: const Duration(minutes: 1),
            ),
          ),
        ],
      ),
    );

    final call = drawn.items.single as ToolCall;
    expect(call.running, isFalse);
    expect(
      call.starts,
      CallRun(
        _map,
        type: 'Explore',
        end: RunEnd(RunEnding.done, at: _ended),
        tokens: 21000,
        took: const Duration(minutes: 1),
      ),
    );
  });

  test(
    "Given a page with a subagent's call that says how its run ended, and Claude's answer as it began, which names the run alone, "
    'when the app draws it, '
    'then the call keeps how it ended, its tokens and its time.',
    () {
      final drawn = pageOf(
        wire.ChatPage(
          items: [
            _item(
              'call',
              wire.ChatItemKind.toolCall,
              callId: 'c-1',
              ran: wire.CallRun(
                id: _map,
                agentType: 'Explore',
                end: wire.RunEnd(how: wire.RunEnding.done, at: _ended),
                tokens: 21000,
                took: const Duration(minutes: 1),
              ),
            ),
            _item(
              'result',
              wire.ChatItemKind.toolResult,
              callId: 'c-1',
              ran: wire.CallRun(id: _map),
            ),
          ],
        ),
      );

      expect(
        (drawn.items.single as ToolCall).starts,
        CallRun(
          _map,
          type: 'Explore',
          end: RunEnd(RunEnding.done, at: _ended),
          tokens: 21000,
          took: const Duration(minutes: 1),
        ),
      );
    },
  );

  test(
    "Given a subagent's call the app holds, its run ended by a first result, "
    'when its result comes again with none named, '
    'then the call still opens the run it named.',
    () {
      final held = ToolCall(
        id: 'call',
        at: _started,
        name: 'Agent',
        callId: 'c-1',
        starts: const CallRun(_map),
      );

      final now = answeredBy(held, {
        'c-1': (refusal: null, path: null, ran: null),
      });

      expect((now as ToolCall).starts, const CallRun(_map));
    },
  );

  test("Given a run's end and its record in words of a newer server, "
      'when the app reads them, '
      "then the run ended, how isn't told, and it can't be read.", () {
    final end = runEndOf(wire.RunEnd(how: wire.RunEnding.unknown, at: _ended));
    final record = runRecordOf(wire.RunRecord.unknown);

    expect(end, RunEnd(RunEnding.ended, at: _ended));
    expect(record, RunRecord.unread);
  });

  group("Given the app with a command of Review drawings' open,", () {
    late FakeApi api;
    late List<CommandRun> told;
    late bool over;

    setUp(() async {
      api = FakeApi();
      told = [];
      over = false;
      final watching = backendOver(api)
          .watchCommandRun(const ChatId(_drawings), _watch)
          .listen(told.add, onDone: () => over = true);
      addTearDown(watching.cancel);
      await pumpEventQueue();
    });

    test('when the server tells the end of what it printed, '
        "then the app has every field of it the server's.", () async {
      api.commandWatched[(_drawings, _watch)]!.single.add(
        wire.CommandPrinted(
          id: _watch,
          words: 'Watch the build machines',
          code: false,
          command: 'python3 -I machines-watch.py',
          since: _started,
          startedBy: _map,
          printed: 'refused\n',
          from: 81920,
          record: wire.RunRecord.live,
        ),
      );
      await pumpEventQueue();

      final run = told.single;
      expect(
        run.of,
        BackgroundCommand(
          id: _watch,
          words: 'Watch the build machines',
          code: false,
          since: _started,
          startedBy: _map,
        ),
      );
      expect(run.command, 'python3 -I machines-watch.py');
      expect(run.printed, 'refused\n');
      expect(run.from, 81920);
      expect(run.record, RunRecord.live);
      expect(run.end, isNull);
      expect(over, isFalse);
    });

    test('when it fails with the exit code 1 and the server closes its stream, '
        'then the app has that end, and asks for nothing more.', () async {
      final stream = api.commandWatched[(_drawings, _watch)]!.single
        ..add(
          wire.CommandPrinted(
            id: _watch,
            printed: '',
            from: 0,
            end: wire.RunEnd(
              how: wire.RunEnding.failed,
              at: _ended,
              exitCode: 1,
            ),
            record: wire.RunRecord.live,
          ),
        );
      await stream.close();
      await pumpEventQueue();

      expect(
        told.single.end,
        RunEnd(RunEnding.failed, at: _ended, exitCode: 1),
      );
      expect(over, isTrue);
      expect(api.commandWatched[(_drawings, _watch)], hasLength(1));
    });
  });

  group(
    "Given a phone's client of its PC's server, which tells where Review drawings' subagents are, one's run and what a command printed,",
    () {
      late ClientApi api;

      setUpAll(reachLoopback);

      setUp(() async {
        final server = await fakeRuddr(
          0,
          tells: {
            'chat.watchSubagents': wire.SubagentsNow(
              subagents: [wire.SubagentAt(id: _map)],
            ),
            'chat.watchSubagent': wire.SubagentEvent(
              run: wire.SubagentRun(id: _map, record: wire.RunRecord.live),
            ),
            'chat.watchCommand': wire.CommandPrinted(
              id: _watch,
              command: 'python3 -I machines-watch.py',
              printed: 'refused\n',
              from: 0,
              record: wire.RunRecord.live,
            ),
          },
        );
        api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
        addTearDown(api.close);
      });

      test(
        'when its network changes while it watches where the subagents are, '
        'then that watch ends there, as every watch does, to open anew.',
        () async {
          final watch = StreamIterator(api.watchSubagents(_drawings));
          addTearDown(watch.cancel);
          final told = await watch.moveNext();

          api.cutStreams();
          final ended = await _ends(watch);

          expect((told: told, ended: ended), (told: true, ended: true));
        },
      );

      test(
        "when its network changes with a subagent's run open, "
        "then the run's watch ends there, as every watch does, to open anew.",
        () async {
          final watch = StreamIterator(api.watchSubagent(_drawings, _map));
          addTearDown(watch.cancel);
          final told = await watch.moveNext();

          api.cutStreams();
          final ended = await _ends(watch);

          expect((told: told, ended: ended), (told: true, ended: true));
        },
      );

      test(
        'when its network changes with a command open, '
        "then the command's watch ends there, as every watch does, to open anew.",
        () async {
          final watch = StreamIterator(api.watchCommand(_drawings, _watch));
          addTearDown(watch.cancel);
          final told = await watch.moveNext();

          api.cutStreams();
          final ended = await _ends(watch);

          expect((told: told, ended: ended), (told: true, ended: true));
        },
      );
    },
  );
}
