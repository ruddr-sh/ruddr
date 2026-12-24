import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/process_runs.dart';
import '../terminals/support/terminals_world.dart';

/// What a chat left running ends with it (S628), each test on a real hc
/// core of its own, of the version `HC_BIN` names: every process that
/// carries its terminal's address on its core, as hc up to 0.1.18 ended
/// them and hc from 0.1.19 no longer does, whether it runs in a session
/// of its own, under nohup or plain, and one that ignores TERM, as the
/// chat is archived, deleted, stopped or paused; and what was left in a
/// terminal of the chat's own, as its tab's × closes it, or its chat is
/// archived or deleted, and one left out of its shell's tree by a shell
/// that shows none of its environment, as a Mac's login shell. Another
/// chat's runs on.
///
/// What they leave running is a Dart program, which a Mac shows the
/// environment of, as it does an agent's and what it starts, and shows
/// none of its own programs' (MacReader.variableOf); each writes its pid
/// to the file it's given. A session of its own is perl's POSIX setsid
/// ([_ownSession]), which a Mac has where `setsid` isn't.
void main() {
  late String program;
  late String ignoresTerm;

  setUpAll(() async {
    final folder = await Directory.systemTemp.createTemp('left running.');
    addTearDown(() => folder.delete(recursive: true));
    program = await pidProgram(folder.path);
    ignoresTerm = await dartCommand(
      """
import 'dart:async';
import 'dart:io';

void main(List<String> args) {
  for (final signal in [ProcessSignal.sigterm, ProcessSignal.sighup]) {
    signal.watch().listen((_) {});
  }
  File('\${args.single}.part').writeAsStringSync('\$pid');
  File('\${args.single}.part').renameSync(args.single);
  Timer(const Duration(minutes: 10), () {});
}
""",
      name: 'ignores_term.dart',
      folder: folder.path,
    );
  });

  withServerpod('What a chat left running', (sessionBuilder, _) {
    group(
      'Given chat 1\'s agent, at rest, which left a program running in a session of its own, one under nohup, one plain in the background and one in a session of its own that ignores TERM and HUP, and chat 2\'s agent, which left one running in a session of its own,',
      () {
        late TerminalsWorld world;
        late Chat first;
        late String agent;
        late String secondAgent;
        late List<int> firstLeft;
        late List<int> secondLeft;

        setUp(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          final atlas = await world.folder('atlas');
          final project = await world.project('atlas', atlas);
          first = await world.chat(atlas, project: project, paused: false);
          final second = await world.chat(
            await world.folder('harbor'),
            project: project,
            paused: false,
          );
          agent = await world.agentRuns(
            first,
            script:
                '''
$_ownSession $program own-session </dev/null >/dev/null 2>&1
nohup $program nohup </dev/null >/dev/null 2>&1 &
$program background </dev/null >/dev/null 2>&1 &
$_ownSession $ignoresTerm ignores-term </dev/null >/dev/null 2>&1
printf '\\033]7501;state=idle:app=claude\\007'
exec $program
''',
          );
          secondAgent = await world.agentRuns(
            second,
            script:
                '''
$_ownSession $program own-session </dev/null >/dev/null 2>&1
exec $program
''',
          );
          firstLeft = await leftIn(first.cwd, [
            'own-session',
            'nohup',
            'background',
            'ignores-term',
          ]);
          secondLeft = await leftIn(second.cwd, ['own-session']);
          addTearDown(() => endStillRunning([...firstLeft, ...secondLeft]));
          await world.serverStarts();
          await until(
            () =>
                world.agents.recordOf(first.id!)?.liveTerminal != null &&
                world.agents.recordOf(second.id!)?.liveTerminal != null,
            what: 'both chats\' agents live',
          );
        });

        test(
          'when chat 1 is archived, '
          'then each program chat 1 left has ended, and chat 2\'s agent and the one it left run on.',
          () async {
            await world.agents.ask(first.id!, const m.Archive());
            await until(
              () => world.inHc(agent) == null,
              what: 'chat 1\'s terminal gone from hc',
            );

            expect(
              [
                for (final pid in [...firstLeft, ...secondLeft]) runs(pid),
                world.inHc(secondAgent)?.live,
              ],
              [false, false, false, false, true, true],
            );
          },
        );

        test(
          'when chat 1 is deleted, '
          'then each program chat 1 left has ended, and chat 2\'s agent and the one it left run on.',
          () async {
            await world.agents.forget([first.id!]);
            await until(
              () => world.inHc(agent) == null,
              what: 'chat 1\'s terminal gone from hc',
            );

            expect(
              [
                for (final pid in [...firstLeft, ...secondLeft]) runs(pid),
                world.inHc(secondAgent)?.live,
              ],
              [false, false, false, false, true, true],
            );
          },
        );

        test(
          'when chat 1\'s agent is stopped, '
          'then each program chat 1 left has ended, and chat 2\'s agent and the one it left run on.',
          () async {
            await world.agents.stop(agent);
            await until(
              () => world.inHc(agent) == null,
              what: 'chat 1\'s terminal gone from hc',
            );

            expect(
              [
                for (final pid in [...firstLeft, ...secondLeft]) runs(pid),
                world.inHc(secondAgent)?.live,
              ],
              [false, false, false, false, true, true],
            );
          },
        );

        test(
          'when chat 1 is paused, '
          'then each program chat 1 left has ended, and chat 2\'s agent and the one it left run on.',
          () async {
            await world.agents.ask(first.id!, const m.Pause());
            await until(
              () => world.inHc(agent) == null,
              what: 'chat 1\'s terminal gone from hc',
            );

            expect(
              [
                for (final pid in [...firstLeft, ...secondLeft]) runs(pid),
                world.inHc(secondAgent)?.live,
              ],
              [false, false, false, false, true, true],
            );
          },
        );
      },
    );

    group(
      'Given a terminal of chat 1\'s own, where you left a program running in a session of its own and one under nohup, and a terminal of chat 2\'s own, where you left one running in a session of its own,',
      () {
        late TerminalsWorld world;
        late Chat first;
        late String own;
        late String others;
        late List<int> firstLeft;
        late List<int> secondLeft;

        setUp(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          final atlas = await world.folder('atlas');
          final project = await world.project('atlas', atlas);
          first = await world.chat(atlas, project: project);
          final second = await world.chat(
            await world.folder('harbor'),
            project: project,
          );
          await world.serverStarts();
          own = (await world.terminals.open(first.id!)).address;
          others = (await world.terminals.open(second.id!)).address;
          await world.types(
            own,
            '$_ownSession $program own-session </dev/null >/dev/null 2>&1; '
            'nohup $program nohup </dev/null >/dev/null 2>&1 &',
          );
          await world.types(
            others,
            '$_ownSession $program own-session </dev/null >/dev/null 2>&1',
          );
          firstLeft = await leftIn(first.cwd, ['own-session', 'nohup']);
          secondLeft = await leftIn(second.cwd, ['own-session']);
          addTearDown(() => endStillRunning([...firstLeft, ...secondLeft]));
        });

        test(
          'when its tab\'s × is pressed, '
          'then each program left in it has ended, and chat 2\'s terminal and the one left there run on.',
          () async {
            await world.terminals.end(own);
            await until(
              () => world.inHc(own) == null,
              what: 'chat 1\'s terminal gone from hc',
            );

            expect(
              [
                for (final pid in [...firstLeft, ...secondLeft]) runs(pid),
                world.inHc(others)?.live,
              ],
              [false, false, true, true],
            );
          },
        );

        test(
          'when chat 1 is archived, '
          'then each program left in its terminal has ended, and chat 2\'s terminal and the one left there run on.',
          () async {
            await world.agents.ask(first.id!, const m.Archive());
            await until(
              () => world.inHc(own) == null,
              what: 'chat 1\'s terminal gone from hc',
            );

            expect(
              [
                for (final pid in [...firstLeft, ...secondLeft]) runs(pid),
                world.inHc(others)?.live,
              ],
              [false, false, true, true],
            );
          },
        );

        test(
          'when chat 1 is deleted, '
          'then each program left in its terminal has ended, and chat 2\'s terminal and the one left there run on.',
          () async {
            await world.agents.forget([first.id!]);
            await until(
              () => world.inHc(own) == null,
              what: 'chat 1\'s terminal gone from hc',
            );

            expect(
              [
                for (final pid in [...firstLeft, ...secondLeft]) runs(pid),
                world.inHc(others)?.live,
              ],
              [false, false, true, true],
            );
          },
        );
      },
    );

    group(
      'Given a terminal of chat 1\'s own, whose shell shows none of its environment, as a Mac\'s login shell, where you left a program running out of the shell\'s tree with ( … & ),',
      () {
        late TerminalsWorld world;
        late String own;
        late int left;

        setUp(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          final atlas = await world.folder('atlas');
          final first = await world.chat(
            atlas,
            project: await world.project('atlas', atlas),
          );
          final hidden = <int>{};
          await world.serverStarts(
            system: ShowsNoEnvironmentOf(SystemReader.here(), hidden),
          );
          own = (await world.terminals.open(first.id!)).address;
          hidden.add(world.inHc(own)!.pid!);
          await world.types(
            own,
            '( $program out-of-tree </dev/null >/dev/null 2>&1 & )',
          );
          [left] = await leftIn(first.cwd, ['out-of-tree']);
          addTearDown(() => endStillRunning([left]));
        });

        test(
          'when its tab\'s × is pressed, '
          'then the program has ended.',
          () async {
            await world.terminals.end(own);
            await until(
              () => world.inHc(own) == null,
              what: 'chat 1\'s terminal gone from hc',
            );

            expect(runs(left), isFalse);
          },
        );
      },
    );
    // Its server writes as it goes, outside each test's transaction.
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// Runs the program that follows it in a session of its own, as `setsid`
/// does: forked first, so that a shell's job, which leads its own group,
/// can leave it too; it fails where it can't (mechanics only).
const _ownSession =
    "perl -MPOSIX -e 'fork and exit; POSIX::setsid() == \$\$ or die \"setsid: \$!\"; exec @ARGV or die'";
