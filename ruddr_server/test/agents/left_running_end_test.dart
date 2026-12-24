import 'dart:convert';
import 'dart:io';

import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/process_runs.dart';
import '../terminals/support/terminals_world.dart';

/// What a chat's program left running ends as that program ends by itself
/// (S637), each test on a real hc core of its own, of the version `HC_BIN`
/// names: an agent's crash, its `/exit`, an `exit` typed in a chat's own
/// shell, and one that ended while the server was away; and as the server
/// stops an agent by its kill alone, as a second on another chat's
/// session, and as the server stops while it waits out a program that
/// ignores TERM. hc up to 0.1.18
/// ended what a program left as it ended; from 0.1.19 it no longer does,
/// so the server does, by the terminal's address on its core, which what
/// a program left carries (TerminalLeftovers).
///
/// What a program leaves running is a Dart program under nohup
/// ([pidProgram]), which writes its pid to the file it's given; an agent
/// crashes as the test kills it, as a crash's signal does.
void main() {
  late String program;
  late String ignoresTerm;
  final hc = ScratchCore.binary!;

  setUpAll(() async {
    final folder = await Directory.systemTemp.createTemp('left running.');
    addTearDown(() => folder.delete(recursive: true));
    program = await pidProgram(folder.path);
    ignoresTerm = await ignoresTermProgram(folder.path);
  });

  withServerpod(
    'What a chat\'s program left as it ended',
    (sessionBuilder, _) {
      group(
        'Given chat 1\'s agent, at rest, which reads what you type and left a program running under nohup, '
        'and chat 2\'s agent, which left one under nohup,',
        () {
          late TerminalsWorld world;
          late String agent;
          late String secondAgent;
          late int firstLeft;
          late int secondLeft;

          setUp(() async {
            world = await TerminalsWorld.make(sessionBuilder);
            final atlas = await world.folder('atlas');
            final project = await world.project('atlas', atlas);
            final first = await world.chat(
              atlas,
              project: project,
              paused: false,
            );
            final second = await world.chat(
              await world.folder('harbor'),
              project: project,
              paused: false,
            );
            agent = await world.agentRuns(first, script: _readsAfter(program));
            secondAgent = await world.agentRuns(
              second,
              script: _leavesOne(program),
            );
            [firstLeft] = await leftIn(first.cwd, ['nohup']);
            [secondLeft] = await leftIn(second.cwd, ['nohup']);
            addTearDown(() => endStillRunning([firstLeft, secondLeft]));
            await world.serverStarts();
            await until(
              () =>
                  world.inHc(agent)?.live == true &&
                  world.inHc(secondAgent)?.live == true,
              what: 'both chats\' agents live',
            );
          });

          test(
            'when chat 1\'s agent crashes, '
            'then the program it left has ended, and chat 2\'s agent and the one it left run on.',
            () async {
              Process.killPid(world.inHc(agent)!.pid!, ProcessSignal.sigkill);
              await until(
                () => !runs(firstLeft),
                what: 'the program chat 1\'s agent left ended',
              );

              expect(
                [
                  runs(firstLeft),
                  runs(secondLeft),
                  world.inHc(secondAgent)?.live,
                ],
                [false, true, true],
              );
            },
          );

          test(
            'when /exit is typed to chat 1\'s agent, '
            'then the program it left has ended, and chat 2\'s agent and the one it left run on.',
            () async {
              await world.types(agent, '/exit');
              await until(
                () => !runs(firstLeft),
                what: 'the program chat 1\'s agent left ended',
              );

              expect(
                [
                  runs(firstLeft),
                  runs(secondLeft),
                  world.inHc(secondAgent)?.live,
                ],
                [false, true, true],
              );
            },
          );
        },
      );

      group(
        'Given chat 1\'s agent, on its chat\'s session, '
        'and chat 2\'s agent, which left a program running under nohup, on chat 1\'s session since after chat 1\'s agent took it, as a resume of another chat\'s session has it,',
        () {
          late TerminalsWorld world;
          late String agent;
          late int left;

          setUp(() async {
            world = await TerminalsWorld.make(sessionBuilder);
            final atlas = await world.folder('atlas');
            final project = await world.project('atlas', atlas);
            final first = await world.chat(
              atlas,
              project: project,
              paused: false,
            );
            final second = await world.chat(
              await world.folder('harbor'),
              project: project,
              paused: false,
            );
            agent = await world.agentRuns(
              first,
              labels: _onSession(first.sessionId!, at: 1000),
            );
            await world.agentRuns(
              second,
              script: _leavesOne(program),
              labels: _onSession(first.sessionId!, at: 2000),
            );
            [left] = await leftIn(second.cwd, ['nohup']);
            addTearDown(() => endStillRunning([left]));
          });

          test(
            'when the server starts, and stops chat 2\'s agent, the second on that session, '
            'then the program chat 2\'s agent left has ended, and chat 1\'s agent runs on.',
            () async {
              await world.serverStarts();
              await until(
                () => !runs(left),
                what: 'the program chat 2\'s agent left ended',
              );

              expect([runs(left), world.inHc(agent)?.live], [false, true]);
            },
          );
        },
      );

      group(
        'Given chat 1\'s agent, at rest, which left a program running under nohup that ignores TERM, on a core that leaves what a program left running, as hc does from 0.1.19, '
        'and crashed since, the server\'s TERM to that program sent and its grace not yet out,',
        () {
          late TerminalsWorld world;
          late int left;

          setUp(() async {
            world = await TerminalsWorld.make(sessionBuilder);
            final atlas = await world.folder('atlas');
            final project = await world.project('atlas', atlas);
            final chat = await world.chat(
              atlas,
              project: project,
              paused: false,
            );
            final agent = await world.agentRuns(
              chat,
              script: _leavesOne(ignoresTerm, named: 'ignores-term'),
            );
            [left] = await leftIn(chat.cwd, ['ignores-term']);
            addTearDown(() => endStillRunning([left]));
            await world.serverStarts();
            await until(
              () => world.inHc(agent)?.live == true,
              what: 'its agent live',
            );
            Process.killPid(world.inHc(agent)!.pid!, ProcessSignal.sigkill);
            await until(
              File('${chat.cwd}/ignores-term.termed').existsSync,
              what: 'the server\'s TERM to the program chat 1\'s agent left',
            );
          });

          test(
            'when the server stops, '
            'then the program it left has ended.',
            () async {
              await world.serverStops();

              expect(runs(left), isFalse);
            },
          );
        },
        skip: _coreEndsLeftovers
            ? 'this hc ends what a program left itself, as 0.1.18 does'
            : null,
      );

      group(
        'Given chat 1\'s agent, at rest, which left a program running under nohup, '
        'and its server stopped and started again since,',
        () {
          late TerminalsWorld world;
          late String agent;
          late int left;

          setUp(() async {
            world = await TerminalsWorld.make(sessionBuilder);
            final atlas = await world.folder('atlas');
            final project = await world.project('atlas', atlas);
            final chat = await world.chat(
              atlas,
              project: project,
              paused: false,
            );
            agent = await world.agentRuns(chat, script: _readsAfter(program));
            [left] = await leftIn(chat.cwd, ['nohup']);
            addTearDown(() => endStillRunning([left]));
            await world.serverStarts();
            await until(
              () => world.inHc(agent)?.live == true,
              what: 'its agent live',
            );
            await world.serverStops();
            await world.serverStarts();
            await until(
              () => world.inHc(agent)?.live == true,
              what: 'its agent live',
            );
          });

          test(
            'when chat 1\'s agent crashes, '
            'then the program it left has ended.',
            () async {
              Process.killPid(world.inHc(agent)!.pid!, ProcessSignal.sigkill);
              await until(
                () => !runs(left),
                what: 'the program chat 1\'s agent left ended',
              );

              expect(runs(left), isFalse);
            },
          );
        },
      );

      group(
        'Given chat 1\'s agent, at rest, which left a program running under nohup, '
        'and crashed while its server was stopped,',
        () {
          late TerminalsWorld world;
          late int left;

          setUp(() async {
            world = await TerminalsWorld.make(sessionBuilder);
            final atlas = await world.folder('atlas');
            final project = await world.project('atlas', atlas);
            final chat = await world.chat(
              atlas,
              project: project,
              paused: false,
            );
            final agent = await world.agentRuns(
              chat,
              script: _readsAfter(program),
            );
            [left] = await leftIn(chat.cwd, ['nohup']);
            addTearDown(() => endStillRunning([left]));
            await world.serverStarts();
            await until(
              () => world.inHc(agent)?.live == true,
              what: 'its agent live',
            );
            final crashed = world.inHc(agent)!.pid!;
            await world.serverStops();
            Process.killPid(crashed, ProcessSignal.sigkill);
            await until(() => !runs(crashed), what: 'its agent crashed');
          });

          test(
            'when the server starts again, '
            'then the program it left has ended.',
            () async {
              await world.serverStarts();
              await until(
                () => !runs(left),
                what: 'the program chat 1\'s agent left ended',
              );

              expect(runs(left), isFalse);
            },
          );
        },
      );

      group(
        'Given chat 1\'s agent, at rest, which left a program running under nohup and crashed, '
        'and chat 1\'s agent back in a new terminal while its server was stopped, which left one under nohup too,',
        () {
          late TerminalsWorld world;
          late String back;
          late int left;

          setUp(() async {
            world = await TerminalsWorld.make(sessionBuilder);
            final atlas = await world.folder('atlas');
            final project = await world.project('atlas', atlas);
            final chat = await world.chat(
              atlas,
              project: project,
              paused: false,
            );
            final agent = await world.agentRuns(
              chat,
              script: _readsAfter(program),
            );
            final [crashedLeft] = await leftIn(chat.cwd, ['nohup']);
            addTearDown(() => endStillRunning([crashedLeft]));
            await world.serverStarts();
            await until(
              () => world.inHc(agent)?.live == true,
              what: 'its agent live',
            );
            Process.killPid(world.inHc(agent)!.pid!, ProcessSignal.sigkill);
            await until(
              () => !runs(crashedLeft),
              what: 'the program its crashed agent left ended',
            );
            await world.serverStops();
            back = await world.agentRuns(
              chat,
              script: _leavesOne(program, named: 'nohup-back'),
            );
            [left] = await leftIn(chat.cwd, ['nohup-back']);
            addTearDown(() => endStillRunning([left]));
          });

          test(
            'when the server starts again and its ends are done, '
            'then the program the new terminal left runs on.',
            () async {
              await world.serverStarts();
              await until(
                () => world.inHc(back)?.live == true,
                what: 'its agent back',
              );
              await world.hcCaughtUp();
              await world.agents.leftovers!.settled;

              expect(runs(left), isTrue);
            },
          );
        },
      );

      group(
        'Given chat 1\'s agent, at rest, which left a program running under nohup, '
        'and started chat 2\'s agent from its terminal, as `ruddr agent start` has hc start one, a terminal of its own with no parent, which left one under nohup,',
        () {
          late TerminalsWorld world;
          late String agent;
          late String started;
          late int firstLeft;
          late int secondLeft;

          setUp(() async {
            world = await TerminalsWorld.make(sessionBuilder);
            final atlas = await world.folder('atlas');
            final project = await world.project('atlas', atlas);
            final first = await world.chat(
              atlas,
              project: project,
              paused: false,
            );
            final second = await world.chat(
              await world.folder('harbor'),
              project: project,
              paused: false,
            );
            final secondScript = _leavesOne(program).replaceAll("'", "'\\''");
            agent = await world.agentRuns(
              first,
              script:
                  '''
"$hc" run --bg --no-parent --json --cwd "${second.cwd}" --label app=ruddr --label ruddr.agent=claude --label ruddr.chat=${second.id} -- sh -c '$secondScript' > "${first.cwd}/started.json"
${_readsAfter(program)}''',
            );
            [firstLeft] = await leftIn(first.cwd, ['nohup']);
            [secondLeft] = await leftIn(second.cwd, ['nohup']);
            addTearDown(() => endStillRunning([firstLeft, secondLeft]));
            started =
                (jsonDecode(
                          File('${first.cwd}/started.json').readAsStringSync(),
                        )
                        as Map)['address']
                    as String;
            await world.serverStarts();
            await until(
              () =>
                  world.inHc(agent)?.live == true &&
                  world.inHc(started)?.live == true,
              what: 'both chats\' agents live',
            );
          });

          test(
            'when chat 1\'s agent crashes, '
            'then the program it left has ended, and chat 2\'s agent and the one it left run on.',
            () async {
              Process.killPid(world.inHc(agent)!.pid!, ProcessSignal.sigkill);
              await until(
                () => !runs(firstLeft),
                what: 'the program chat 1\'s agent left ended',
              );

              expect(
                [runs(firstLeft), runs(secondLeft), world.inHc(started)?.live],
                [false, true, true],
              );
            },
          );
        },
      );

      group(
        'Given chat 1\'s agent, at rest, which left a program running under nohup, '
        'and started a scratch core of its own from its terminal, as a test does, in its session\'s environment, with a terminal whose program runs,',
        () {
          late TerminalsWorld world;
          late String agent;
          late int left;
          late int scratchCore;
          late int scratchProgram;

          setUp(() async {
            world = await TerminalsWorld.make(sessionBuilder);
            final atlas = await world.folder('atlas');
            final project = await world.project('atlas', atlas);
            final chat = await world.chat(
              atlas,
              project: project,
              paused: false,
            );
            final scratch = await _ScratchFolders.make();
            final env = scratch.assignments;
            agent = await world.agentRuns(
              chat,
              script:
                  '''
mkdir -p '${scratch.home}' '${scratch.runtime}' && chmod 700 '${scratch.runtime}'
env $env "$hc" server start --json > "${chat.cwd}/core.json"
env $env "$hc" run --bg --no-parent --json -- $program scratch-program > /dev/null
${_readsAfter(program)}''',
            );
            [left, scratchProgram] = await leftIn(chat.cwd, [
              'nohup',
              'scratch-program',
            ]);
            scratchCore =
                (jsonDecode(File('${chat.cwd}/core.json').readAsStringSync())
                        as Map)['pid']
                    as int;
            addTearDown(() async {
              await Process.run(
                hc,
                ['server', 'stop'],
                environment: scratch.environment,
                includeParentEnvironment: false,
              );
              endStillRunning([left, scratchProgram, scratchCore]);
              await scratch.remove();
            });
            await world.serverStarts();
            await until(
              () => world.inHc(agent)?.live == true,
              what: 'its agent live',
            );
          });

          test(
            'when chat 1\'s agent crashes, '
            'then the program it left has ended, and the scratch core and its terminal\'s program run on.',
            () async {
              Process.killPid(world.inHc(agent)!.pid!, ProcessSignal.sigkill);
              await until(
                () => !runs(left),
                what: 'the program chat 1\'s agent left ended',
              );

              expect(
                [runs(left), runs(scratchCore), runs(scratchProgram)],
                [false, true, true],
              );
            },
          );
        },
      );

      group(
        'Given a terminal of yours on the server\'s core that isn\'t Ruddr\'s, whose program reads what you type and left a program running under nohup, '
        'and chat 1\'s agent, at rest, which left one under nohup, on a core that leaves what a program left running, as hc does from 0.1.19,',
        () {
          late TerminalsWorld world;
          late String agent;
          late int yours;
          late int yoursLeft;
          late int agentLeft;

          setUp(() async {
            world = await TerminalsWorld.make(sessionBuilder);
            final atlas = await world.folder('atlas');
            final project = await world.project('atlas', atlas);
            final chat = await world.chat(
              atlas,
              project: project,
              paused: false,
            );
            final tide = await world.folder('tide');
            await world.runsOutside(
              tide,
              script:
                  'echo \$\$ > .shell && mv .shell shell\n${_readsAfter(program)}',
            );
            agent = await world.agentRuns(chat, script: _readsAfter(program));
            [yours, yoursLeft] = await leftIn(tide, ['shell', 'nohup']);
            [agentLeft] = await leftIn(chat.cwd, ['nohup']);
            addTearDown(() => endStillRunning([yoursLeft, agentLeft]));
            await world.serverStarts();
            await until(
              () => world.inHc(agent)?.live == true,
              what: 'its agent live',
            );
          });

          test(
            'when your terminal\'s program ends, and then chat 1\'s agent crashes, '
            'then the program your terminal left runs on, and the one chat 1\'s agent left has ended.',
            () async {
              Process.killPid(yours, ProcessSignal.sigkill);
              await until(
                () => !runs(yours),
                what: 'your terminal\'s program ended',
              );
              Process.killPid(world.inHc(agent)!.pid!, ProcessSignal.sigkill);
              await until(
                () => !runs(agentLeft),
                what: 'the program chat 1\'s agent left ended',
              );

              expect([runs(yoursLeft), runs(agentLeft)], [true, false]);
            },
          );
        },
        skip: _coreEndsLeftovers
            ? 'this hc ends what a program left itself, as 0.1.18 does'
            : null,
      );

      group(
        'Given chat 1\'s agent, at rest, which left a program running under nohup, on a core that ends what a program left as the program ends, as hc does up to 0.1.18,',
        () {
          late TerminalsWorld world;
          late int chatId;
          late String agent;
          late int left;

          setUp(() async {
            world = await TerminalsWorld.make(sessionBuilder);
            final atlas = await world.folder('atlas');
            final project = await world.project('atlas', atlas);
            final chat = await world.chat(
              atlas,
              project: project,
              paused: false,
            );
            chatId = chat.id!;
            agent = await world.agentRuns(chat, script: _readsAfter(program));
            [left] = await leftIn(chat.cwd, ['nohup']);
            addTearDown(() => endStillRunning([left]));
            await world.serverStarts();
            await until(
              () => world.inHc(agent)?.live == true,
              what: 'its agent live',
            );
          });

          test(
            'when chat 1\'s agent crashes and the server\'s ends are done, '
            'then the server\'s log names nothing it ended, as hc ended it all first.',
            () async {
              final ended = terminalEnds(world.agents, chatId, agent);
              Process.killPid(world.inHc(agent)!.pid!, ProcessSignal.sigkill);
              await ended();
              await world.hcCaughtUp();
              await world.agents.leftovers!.settled;

              expect(
                [
                  runs(left),
                  world.logged.where((line) => line.contains('left running')),
                ],
                [false, isEmpty],
              );
            },
          );
        },
        skip: _coreEndsLeftovers
            ? null
            : 'this hc leaves what a program left running, as 0.1.19 does',
      );

      group(
        'Given a terminal of chat 1\'s own, where you left a program running under nohup, '
        'and a terminal of chat 2\'s own, where you left one under nohup,',
        () {
          late TerminalsWorld world;
          late String others;
          late String own;
          late int firstLeft;
          late int secondLeft;

          setUp(() async {
            world = await TerminalsWorld.make(sessionBuilder);
            final atlas = await world.folder('atlas');
            final project = await world.project('atlas', atlas);
            final first = await world.chat(atlas, project: project);
            final second = await world.chat(
              await world.folder('harbor'),
              project: project,
            );
            await world.serverStarts();
            own = (await world.terminals.open(first.id!)).address;
            others = (await world.terminals.open(second.id!)).address;
            for (final terminal in [own, others]) {
              await world.types(
                terminal,
                'nohup $program nohup </dev/null >/dev/null 2>&1 &',
              );
            }
            [firstLeft] = await leftIn(first.cwd, ['nohup']);
            [secondLeft] = await leftIn(second.cwd, ['nohup']);
            addTearDown(() => endStillRunning([firstLeft, secondLeft]));
          });

          test(
            'when you type exit in chat 1\'s, '
            'then the program left in it has ended, and chat 2\'s terminal and the one left there run on.',
            () async {
              await world.types(own, 'exit');
              await until(
                () => !runs(firstLeft),
                what: 'the program left in chat 1\'s terminal ended',
              );

              expect(
                [runs(firstLeft), runs(secondLeft), world.inHc(others)?.live],
                [false, true, true],
              );
            },
          );
        },
      );
      // Its server writes as it goes, outside each test's transaction.
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A stand-in agent's script that leaves [program] running under nohup,
/// writing its pid to `nohup`, says it's at rest as Claude does, and reads
/// a line of what you type: `/exit` ends it, as Claude's does; else it
/// runs on (mechanics only).
String _readsAfter(String program) =>
    '''
nohup $program nohup </dev/null >/dev/null 2>&1 &
printf '\\033]7501;state=idle:app=claude\\007'
read line
[ "\$line" = /exit ] && exit 0
exec $program
''';

/// The labels of an agent's terminal on [session] since [at], in ms since
/// the epoch, as its session's hook writes them (mechanics only).
Map<String, String> _onSession(String session, {required int at}) => {
  'ruddr.session': session,
  'ruddr.s.$session': jsonEncode({'source': 'resume', 'at': at}),
};

/// A stand-in agent's script that leaves [program] running under nohup,
/// writing its pid to [named], and runs on (mechanics only).
String _leavesOne(String program, {String named = 'nohup'}) =>
    '''
nohup $program $named </dev/null >/dev/null 2>&1 &
exec $program
''';

/// Whether the core `HC_BIN` names ends what a program left as the
/// program ends, as hc did up to 0.1.18, in its holder's reap; from 0.1.19
/// it leaves it running.
final _coreEndsLeftovers = () {
  final said = '${Process.runSync(ScratchCore.binary!, ['--version']).stdout}';
  final version = said.trim().split(' ').last.split('.').map(int.parse);
  final [major, minor, patch] = version.toList();
  return major == 0 && (minor == 0 || minor == 1 && patch <= 18);
}();

/// The folders of a scratch core an agent starts in its own session's
/// environment, as a test does: its `HC_SESSION`, home and XDG folders,
/// its runtime folder short, as a socket's path must be (mechanics only).
final class _ScratchFolders {
  _ScratchFolders._(this._root, this._runtime);

  static Future<_ScratchFolders> make() async => _ScratchFolders._(
    await Directory.systemTemp.createTemp('s637-core.'),
    await Directory('/tmp').createTemp('s637.'),
  );

  final Directory _root;
  final Directory _runtime;

  String get home => '${_root.path}/home';
  String get runtime => '${_runtime.path}/r';

  /// Its variables, for its core and the calls to it.
  Map<String, String> get environment => {
    'HOME': home,
    'PATH': '/usr/local/bin:/usr/bin:/bin',
    'HC_SESSION': 's637-scratch',
    'XDG_RUNTIME_DIR': runtime,
    'XDG_STATE_HOME': '${_root.path}/state',
    'XDG_CONFIG_HOME': '${_root.path}/config',
    'XDG_DATA_HOME': '${_root.path}/data',
  };

  /// [environment] as `env`'s assignments, each quoted for a shell.
  String get assignments => [
    for (final MapEntry(:key, :value) in environment.entries) "$key='$value'",
  ].join(' ');

  Future<void> remove() async {
    await _root.delete(recursive: true);
    await _runtime.delete(recursive: true);
  }
}
