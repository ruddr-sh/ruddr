// A live run's terminals (S183; S179's script probe, made the live
// tier's): the agent launched by the server's recipe under `script`, which
// logs its terminal's output and input byte for byte with their timing, on
// a scratch hc core of the run's own, in a scratch folder, on its cheapest
// model. Where its command line names its hooks, as Claude's `--settings`
// does, each runs behind a wrapper that keeps its input and when it ran,
// for the player to run it there. Each scenario, as the tests that play it
// answer it, raw in `<out>/<scenario>`, for into_kit.dart.
import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';

import '../../test/contract/support/kit.dart';
import 'agents.dart';
import 'hooks.dart';
import 'probe_core.dart';

/// A terminal a live run records: its name in the kit's `terminal/`, the
/// permission mode it runs in, the task and message typed into it, and
/// for a command it asks to run, the answer its hook takes, the reason
/// with it, and how long the hook waits for one, as Allow? answers.
typedef Scenario = ({
  String name,
  String? mode,
  List<String> typed,
  String? reply,
  String? why,
  int? timeout,
});

/// The terminals a live run records of an agent whose kit names [allow]
/// as the way it asks: a launch with a task, then a message, for every
/// agent; for one that asks through a hook, each way Allow? is answered,
/// and its own dialog once the hook gives up.
List<Scenario> scenarios(LiveAgent agent, String? allow) => [
  (
    name: 'launch',
    mode: null,
    typed: ['Reply with one word: hello.', 'Reply with one word: again.'],
    reply: null,
    why: null,
    timeout: null,
  ),
  if (allow == 'hook' && agent.hookTerminals) ...[
    for (final (name, command, reply, why, timeout) in const [
      ('allow', 'touch notes.txt', 'allow', null, null),
      ('deny', 'rm -rf build', 'deny', null, null),
      (
        'deny_why',
        'rm -rf dist',
        'deny',
        'Denied by your coordinator: Stay inside build/.',
        null,
      ),
      ('dialog', 'touch later.txt', null, null, 1),
    ])
      (
        name: name,
        mode: 'default',
        typed: ['Run `$command` with ${agent.shell}, then reply done.'],
        reply: reply,
        why: why,
        timeout: timeout,
      ),
  ],
];

/// Records [agent]'s terminals, as [kit] says it asks, into [out], each
/// running [cli], the run's resolved CLI, with [exports], its home of the
/// run's own where it has one (LiveAgent.ownHome).
Future<void> recordTerminals(
  LiveAgent agent,
  Kit kit,
  String out,
  String repoHooks, {
  required String cli,
  Map<String, String> exports = const {},
  void Function(String line) note = print,
}) async {
  for (final scenario in scenarios(agent, kit.way('allow'))) {
    final rec = await Directory('$out/${scenario.name}').create(
      recursive: true,
    );
    final probe = await ProbeCore.start(
      cli: cli,
      exports: {
        ...exports,
        if (scenario.timeout case final timeout?)
          'RUDDR_APPROVAL_TIMEOUT': '$timeout',
      },
    );
    try {
      final recipe = LaunchRecipe.forAgent(
        kind: agent.kind,
        chatId: 1,
        hooksDirectory: '${probe.root}/hooks',
        model: agent.model,
        effort: 'low',
        permissionMode: scenario.mode,
        cwd: probe.work,
      );
      // A hook the player can run only where the command line names it.
      if (recipe.argv.contains('--settings')) {
        await recordingHooks(
          repoHooks,
          '${probe.root}/hooks',
          '${rec.path}/hooks',
        );
      } else {
        await Process.run('cp', ['-r', repoHooks, '${probe.root}/hooks']);
      }
      final terminal = await probe.run(
        recipe,
        wrap: (program) => [
          '/bin/sh',
          '-c',
          'date +%s%N > "${rec.path}/start"; '
              'exec script -q -f --log-io "${rec.path}/io.log" '
              '--log-timing "${rec.path}/timing.log" -m advanced '
              '-c "\$0"',
          program,
        ],
      );
      await probe.settle(terminal);
      for (final text in scenario.typed) {
        final turn = await probe.turnOf(terminal);
        await probe.send(terminal, text);
        if (scenario.reply case final reply?) {
          final ask = await until(
            () async => ProbeCore.askIn(await probe.labels(terminal)),
            'its ask',
          );
          await probe.label(terminal, {
            'ruddr.reply.$ask': reply,
            'ruddr.why.$ask': ?scenario.why,
          });
        } else if (scenario.timeout != null) {
          // Its hook gives up: its own dialog, answered with Enter.
          await until(
            () async =>
                (await probe.screenText(
                  terminal,
                )).contains('Do you want to proceed?')
                ? true
                : null,
            'its own dialog',
          );
          await Future<void>.delayed(const Duration(milliseconds: 500));
          await probe.keys(terminal, ['enter']);
        }
        await probe.rested(terminal, since: turn);
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      await probe.kill(terminal);
      await Future<void>.delayed(const Duration(seconds: 1));
      note('${agent.name}: its ${scenario.name} terminal');
    } finally {
      await probe.stop();
    }
  }
}
