@Timeout(Duration(minutes: 5))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../chats/support/resume_world.dart' show claudeApiError;
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/executables.dart' show writeExecutable;
import '../support/kernel_programs.dart';

/// Ruddr's look at a subscription with no message (S223; TokenReads), heard
/// (S664): the line its terminal's status line draws reaches the server
/// through the real hook, `hooks/statusline.sh` and `ruddr hook statusline`,
/// run by the command and in the environment the server gave the terminal,
/// against the compiled server on a fake hc core. Before S664 that
/// environment carried no token, so the hook sent nothing, and a
/// subscription you reset yourself stayed out.
void main() {
  /// The CLI, `ruddr`, as an executable.
  late String cli;

  setUpAll(() async {
    final client = '${Directory.current.parent.path}/ruddr_client';
    final folder = await Directory.systemTemp.createTemp('look-cli.');
    addTearDown(() => folder.delete(recursive: true));
    final packages = '$client/.dart_tool/package_config.json';
    final program = await kernelProgram(
      '$client/bin/ruddr.dart',
      packages: packages,
      folder: folder.path,
    );
    cli = '${folder.path}/ruddr';
    writeExecutable(
      cli,
      '#!/bin/sh\n'
      'exec ${Platform.resolvedExecutable} --packages=$packages $program "\$@"\n',
    );
  });

  /// The compiled server on [core], with Ruddr's hooks and its CLI (mechanics
  /// only).
  Future<StartedServer> serverOn(FakeHcCore core) => StartedServer.start(
    environment: {'HC_SOCKET': core.socketPath, 'RUDDR_CLI': cli},
    hooks: {
      'statusline.sh': 'hooks/statusline.sh',
      'cli.sh': 'hooks/cli.sh',
    },
    agents: {'claude'},
  );

  /// Your app on [server], with [token] (mechanics only).
  Client appOn(StartedServer server, String token) {
    final app = Client('http://127.0.0.1:${server.port}/')
      ..authKeyProvider = PairedKey(token);
    addTearDown(app.close);
    return app;
  }

  /// The server's look number [at], counted from 0, once hc was asked for
  /// it: its terminal, and what it was run with.
  Future<({String terminal, Map<String, Object?> run})> lookOn(
    FakeTerminals terminals, {
    required int at,
  }) async {
    List<MapEntry<String, Map<String, Object?>>> looks() => [
      for (final MapEntry(:key, :value) in terminals.records.entries)
        if ((value['labels']! as Map).containsKey('ruddr.read'))
          MapEntry(key, value),
    ];
    // A look that ended took its terminal with it.
    await until(
      () =>
          terminals.core.calls.where(_isLook).length > at && looks().isNotEmpty,
      what: 'look $at',
    );
    return (
      terminal: looks().last.key,
      run: terminals.core.calls.where(_isLook).elementAt(at).$2,
    );
  }

  /// Draws a status line of Claude's in [terminal], its week [week]% used
  /// until [until]: the command the look run as [run] names for it, in the
  /// environment that run was given, as Claude runs it. [server]'s port is
  /// the one the system gave it, where its launches name the 0 it asked
  /// for.
  Future<void> draws(
    StartedServer server,
    Map<String, Object?> run, {
    required String terminal,
    required int week,
    required DateTime until,
  }) async {
    final argv = (run['argv']! as List).cast<String>();
    final settings = jsonDecode(argv[argv.indexOf('--settings') + 1]) as Map;
    final process = await Process.start(
      '/bin/sh',
      ['-c', (settings['statusLine'] as Map)['command'] as String],
      environment: {
        ...(run['env']! as Map).cast<String, String>(),
        'RUDDR_SERVER': 'http://127.0.0.1:${server.port}/',
        'HC_TERMINAL_ID': terminal,
        'HOME': server.home,
        'PATH': '/usr/bin:/bin',
      },
      includeParentEnvironment: false,
    );
    process.stdin.write(
      jsonEncode({
        'model': {'id': 'claude-haiku-4-5'},
        'rate_limits': {
          'seven_day': {
            'used_percentage': week,
            'resets_at': until.millisecondsSinceEpoch ~/ 1000,
          },
        },
      }),
    );
    await process.stdin.close();
    await Future.wait([
      process.stdout.drain<void>(),
      process.stderr.drain<void>(),
    ]);
    await untilDone(process.exitCode, 'the status line');
  }

  /// Waits for the second after [time]'s, so that a line drawn from then on
  /// tells a later time than a limit at [time], and than any line drawn
  /// before it: a line tells its own in whole seconds (StatusLines), so one
  /// drawn in the limit's second reads as before it, and one drawn in
  /// another line's as no newer (S671; mechanics only).
  Future<void> secondAfter(DateTime time) => until(
    () =>
        DateTime.now().millisecondsSinceEpoch ~/ 1000 >
        time.millisecondsSinceEpoch ~/ 1000,
    what: 'the second after $time',
  );

  /// Second as Providers shows it in [app], once [holds] is true of it.
  Future<ProviderSubscription> secondOnce(
    Client app,
    bool Function(ProviderSubscription second) holds,
  ) => app.machine
      .watch()
      .expand((event) => event.machine?.providers ?? const <ProviderReading>[])
      .where((provider) => provider.vendor == AgentKind.claude)
      .expand(
        (claude) => claude.subscriptions ?? const <ProviderSubscription>[],
      )
      .firstWhere((each) => each.name == 'Second' && holds(each))
      .timeout(hangAfter);

  final reset = DateTime.now().toUtc().add(const Duration(days: 2));

  group(
    'Given a server that was just given a subscription, Second, and looks at it in a hidden terminal,',
    () {
      late FakeTerminals terminals;
      late StartedServer server;
      late Client app;
      late ({String terminal, Map<String, Object?> run}) look;

      setUpAll(() async {
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        terminals = FakeTerminals(core);
        server = await serverOn(core);
        addTearDown(server.stop);
        app = appOn(server, await server.appToken);
        await app.machine.addSubscription('Second', 'sk-ant-oat01-made-up');
        look = await lookOn(terminals, at: 0);
      });

      group(
        'when the terminal\'s status line draws Second\'s week 36% used,',
        () {
          late double? week;

          setUpAll(() async {
            await draws(
              server,
              look.run,
              terminal: look.terminal,
              week: 36,
              until: reset,
            );
            week = _weekOf(
              await secondOnce(app, (each) => _weekOf(each) != null),
            );
            await until(
              () => !terminals.records.containsKey(look.terminal),
              what: 'the look\'s terminal to go',
            );
          });

          test('then Providers shows Second\'s week 36% used.', () {
            expect(week, 36);
          });

          test(
            'then the look ended: its terminal was stopped and removed.',
            () {
              expect(
                [
                  for (final (method, params) in terminals.core.calls)
                    if (params['terminal'] == look.terminal &&
                        (method == 'terminal.kill' || method == 'terminal.rm'))
                      method,
                ],
                ['terminal.kill', 'terminal.rm'],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a server that looks at Second in a hidden terminal, and Claude\'s chat in a terminal of its own,',
    () {
      late FakeTerminals terminals;
      late StartedServer server;
      late ({String terminal, Map<String, Object?> run}) look;
      late String chat;

      setUpAll(() async {
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        terminals = FakeTerminals(core);
        server = await serverOn(core);
        addTearDown(server.stop);
        final app = appOn(server, await server.appToken);
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        chat = (await app.agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
        )).id;
        await app.machine.addSubscription('Second', 'sk-ant-oat01-made-up');
        look = await lookOn(terminals, at: 0);
      });

      test(
        'when a line that carries the look\'s token is drawn in the chat\'s terminal, and one that carries the chat\'s in the look\'s, '
        'then neither terminal is labelled with what its line showed.',
        () async {
          final chatRun = terminals.core.calls
              .lastWhere(
                (call) => call.$1 == 'terminal.run' && !_isLook(call),
              )
              .$2;
          await draws(
            server,
            look.run,
            terminal: chat,
            week: 36,
            until: reset,
          );
          await draws(
            server,
            {
              ...look.run,
              'env': {
                ...look.run['env']! as Map,
                'RUDDR_TOKEN': (chatRun['env']! as Map)['RUDDR_TOKEN'],
              },
            },
            terminal: look.terminal,
            week: 36,
            until: reset,
          );

          expect(
            [
              for (final terminal in [chat, look.terminal])
                (terminals.records[terminal]!['labels']! as Map).containsKey(
                  'ruddr.limits',
                ),
            ],
            [false, false],
          );
        },
      );
    },
  );

  group(
    'Given a chat pinned to Second, whose week it used up, waiting for its reset in two days, and a server started since,',
    () {
      late FakeTerminals terminals;
      late StartedServer server;
      late Client app;
      late String chat;

      setUpAll(() async {
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        terminals = FakeTerminals(core);
        final first = await serverOn(core);
        addTearDown(first.stop);
        final token = await first.appToken;
        final before = appOn(first, token);
        // Second's week read, and Main's not, a new chat starts on Second.
        await before.machine.addSubscription('Second', 'sk-ant-oat01-made-up');
        final look = await lookOn(terminals, at: 0);
        await draws(
          first,
          look.run,
          terminal: look.terminal,
          week: 90,
          until: reset,
        );
        await secondOnce(before, (each) => _weekOf(each) == 90);
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        final agent = await before.agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
        );
        chat = agent.id;
        await before.agents.pinSubscription(agent.chatId, true);
        final stoppedAt = DateTime.now().toUtc();
        await _stopsOnItsWeek(
          terminals,
          chat,
          transcript: '${folder.path}/s664.jsonl',
          at: stoppedAt,
          resetsAt: reset,
        );
        await _rowsOf(before)
            .firstWhere(
              (row) => row.chatId == agent.chatId && row.interruption != null,
            )
            .timeout(hangAfter);
        server = await first.restarted();
        addTearDown(server.stop);
        app = appOn(server, token);
        // The new server knows the chat runs on Second, held by its limit.
        await secondOnce(
          app,
          (each) => each.chats == 1 && each.outUntil != null,
        );
        await secondAfter(stoppedAt);
      });

      group(
        'when you reset Second at claude.ai, Providers opens, and the look\'s status line draws its week 0% used,',
        () {
          late double? week;

          setUpAll(() async {
            unawaited(app.machine.readProviders().catchError((Object _) {}));
            final look = await lookOn(terminals, at: 1);
            await draws(
              server,
              look.run,
              terminal: look.terminal,
              week: 0,
              until: reset.add(const Duration(days: 5)),
            );
            week = _weekOf(await secondOnce(app, (each) => _weekOf(each) == 0));
            await until(
              () => _typedInto(terminals, chat).isNotEmpty,
              what: 'the chat to go on',
            );
          });

          test('then Providers shows Second\'s week 0% used.', () {
            expect(week, 0);
          });

          test(
            'then the chat goes on at once, two days before the reset it waited for.',
            () {
              expect(
                _typedInto(terminals, chat),
                [contains('Continue where you stopped.')],
              );
            },
          );
        },
      );
    },
  );
}

/// How much of its week [subscription] shows used, in percent; null before
/// any was read.
double? _weekOf(ProviderSubscription subscription) => subscription.windows
    ?.where((window) => window.kind == UsageWindowKind.week)
    .firstOrNull
    ?.usedPercent;

/// Whether [call] is hc's run of a look's terminal.
bool _isLook((String, Map<String, Object?>) call) =>
    call.$1 == 'terminal.run' &&
    (call.$2['labels'] as Map?)?['ruddr.read'] != null;

/// What was typed into [terminal], in order.
List<String> _typedInto(FakeTerminals terminals, String terminal) => [
  for (final (method, params) in terminals.core.calls)
    if (method == 'terminal.send' && params['terminal'] == terminal)
      params['text']! as String,
];

/// Each row [app]'s rail tells, those it starts with first.
Stream<ChatListRow> _rowsOf(Client app) => app.chats.watchList().expand(
  (event) => [...?event.rows, ?event.row],
);

/// Has Claude in [terminal] end a turn at [at] on its week, all used until
/// [resetsAt], as its [transcript] and hc then say it (mechanics only).
Future<void> _stopsOnItsWeek(
  FakeTerminals terminals,
  String terminal, {
  required String transcript,
  required DateTime at,
  required DateTime resetsAt,
}) async {
  await File(transcript).writeAsString('');
  terminals.label(terminal, {
    'ruddr.session': 's664',
    'ruddr.transcript': transcript,
    'ruddr.source': 'startup',
    'ruddr.s.s664': jsonEncode({
      'path': transcript,
      'source': 'startup',
      'at': at.millisecondsSinceEpoch,
    }),
  });
  terminals.status(terminal, 'idle');
  await File(transcript).writeAsString(
    '${claudeApiError('limit', 'You\'ve hit your limit', at, error: 'rate_limit', apiError: 'usage_limit_reached', resetsAt: resetsAt, rateLimitType: 'seven_day')}\n',
  );
  terminals.status(terminal, 'error');
}
