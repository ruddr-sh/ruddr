import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/ask_hook.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The input of Claude's AskUserQuestion call asking "Where does it go?".
const whereItGoes = {
  'questions': [
    {
      'question': 'Where does it go?',
      'header': 'Place',
      'options': [
        {'label': 'Here', 'description': 'Beside the chat.'},
        {'label': 'There', 'description': 'In a window.'},
      ],
      'multiSelect': false,
    },
  ],
};

/// The words the server gives the hook once it opened place/p1.
const opened =
    'The owner answers in Ruddr: your question is the decision place/p1, '
    'waiting in Needs you. Its answer comes typed into your chat, a line of '
    'a `<ruddr-watch>` message. '
    'Ask nothing again, neither in prose nor with AskUserQuestion.';

/// The CLI's denial of the call with [opened], as `ruddr hook ask` prints
/// it (S268).
final denial = jsonEncode({
  'hookSpecificOutput': {
    'hookEventName': 'PreToolUse',
    'permissionDecision': 'deny',
    'permissionDecisionReason': opened,
  },
});

/// The AskUserQuestion hook that opens decisions reaches the Claude chats
/// already running through launch 11 (S66, SPEC §8.6): a chat launched
/// before it asks through a decision after it.
void main() {
  withServerpod(
    'Claude\'s own question opens a decision in the chats already running',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 10 by a server whose hooks are the real ones, reporting session "s66-old", its turn ended, '
        'and a CLI that denies the call with the server\'s words, which open place/p1 for its question,',
        () {
          late AskHook hook;
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            hook = await AskHook.withFakeCli(answer: denial);
            before = await PauseWorld.start(
              builder,
              hooksDirectory: hook.hooks,
            );
            old = await claudeIn(before, session: 's66-old', state: 'done');
            asLaunchedUnder(before, old, 10);
            await before.close();
          });

          group(
            'when the server starts with launch 11 or a later one, '
            'and its Claude asks "Where does it go?" with AskUserQuestion,',
            () {
              late List<String> resumed;
              late String? launch;
              late Map<String, String> environment;
              late AskHookRun run;

              setUpAll(() async {
                final after = await PauseWorld.start(
                  builder,
                  hooksDirectory: hook.hooks,
                  core: before.core,
                  terminals: before.terminals,
                  relaunching: true,
                );
                await until(
                  () =>
                      after.resumedAgentOf(old) != null &&
                      after.stateOf(old.chatId).hcAddress ==
                          after.resumedAgentOf(old)!.id,
                );
                resumed = after.runsOf(old.chatId).last;
                launch = after
                    .agents
                    .gateway
                    .terminals[after.resumedAgentOf(old)!.id]
                    ?.labels['ruddr.launch'];
                environment = [
                  for (final (method, params) in after.core.calls)
                    if (method == 'terminal.run' &&
                        (params['labels'] as Map?)?['ruddr.chat'] ==
                            '${old.chatId}')
                      (params['env'] as Map).cast<String, String>(),
                ].last;
                // Claude runs its settings' hook in the launch's environment.
                run = await hook.run(
                  whereItGoes,
                  environment: environment,
                  settings: resumed[resumed.indexOf('--settings') + 1],
                );
              });

              test(
                'then its agent comes back on its session with the settings that hold the hook.',
                () {
                  expect(int.parse(launch ?? ''), greaterThanOrEqualTo(11));
                  expect(
                    resumed,
                    containsAllInOrder([
                      '--settings',
                      '${hook.hooks}/claude-settings.json',
                      '--resume',
                      's66-old',
                    ]),
                  );
                },
              );

              test(
                'then its hook\'s input goes, whole, to `ruddr hook ask` with its new launch\'s token.',
                () {
                  expect(
                    [
                      for (final call in run.calls)
                        [call.args, jsonDecode(call.input), call.token],
                    ],
                    [
                      [
                        ['hook', 'ask'],
                        {
                          'session_id': 's-1',
                          'hook_event_name': 'PreToolUse',
                          'tool_name': 'AskUserQuestion',
                          'tool_input': whereItGoes,
                          'tool_use_id': 'toolu_1',
                        },
                        environment['RUDDR_TOKEN'],
                      ],
                    ],
                  );
                },
              );

              test(
                'then the hook denies the call with the server\'s words, so it asks through the decision.',
                () {
                  expect(jsonDecode(run.stdout), {
                    'hookSpecificOutput': {
                      'hookEventName': 'PreToolUse',
                      'permissionDecision': 'deny',
                      'permissionDecisionReason': opened,
                    },
                  });
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
