import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/grok/grok_sdk.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/scratch_files.dart';
import '../support/server_process.dart' show compiledServer;
import 'support/grok_kit.dart' show grokNodeAlone;
import 'support/sdk_registry.dart';

/// Cursor's SDK, fetched by the compiled server itself where Grok is
/// installed (S575), from a registry of the test's own on loopback, and
/// what its Grok chats tell once it's here. The server runs from outside
/// the checkout, as an installed one: a program under a package finds that
/// package's own lock, npm's addresses in it.
void main() {
  group(
    'Given the compiled server on a machine with Grok, whose lock names Cursor\'s SDK at a registry that holds its answer, and a Grok chat there of your message and its reply,',
    () {
      late SdkRegistry registry;
      late void Function({int? refused}) letGo;
      late _Machine machine;
      late int chat;

      setUpAll(() async {
        registry = await SdkRegistry.start()
          ..gives('@cursor/sdk', packedSdk());
        letGo = registry.holdsOnce('@cursor/sdk');
        addTearDown(letGo);
        machine = await _Machine.start(registry);
        (:chat, terminal: _) = await machine.chats([
          (
            asked: 'Count the files.',
            at: DateTime.utc(2026, 12, 21, 9),
            reply: 'There are two.',
          ),
        ]);
      });

      group('when the registry gives the SDK once asked for it,', () {
        late List<String> missedBefore;

        setUpAll(() async {
          await until(
            () =>
                registry.asked.isNotEmpty &&
                (machine.missing.lastOrNull?.isNotEmpty ?? false),
            what: 'the machine to lack the SDK, asked for',
          );
          missedBefore = machine.missing.last;
          letGo();
          await until(
            () => machine.missing.last.isEmpty,
            what: 'the machine to lack nothing of Grok\'s',
          );
          await until(
            () => machine.told(chat).length == 2,
            what: 'the chat\'s message and its reply',
          );
        });

        test('then the machine lacked the SDK meanwhile.', () {
          expect(missedBefore, [
            'Grok\'s chats can\'t be read yet: Ruddr is downloading a part it needs.',
          ]);
        });

        test('then the chat tells your message and its reply.', () {
          expect(machine.told(chat), ['Count the files.', 'There are two.']);
        });

        test('then the SDK is in its data folder, asked for once.', () {
          final at = hashOf(machine.lock);
          expect(
            {
              'asked': registry.asked,
              'files': sdkFilesIn('${machine.server.folder}/grok-sdk').keys,
            },
            {
              'asked': ['@cursor/sdk'],
              'files': unorderedEquals([
                '$at/node_modules/@cursor/sdk/package.json',
                '$at/node_modules/@cursor/sdk/index.js',
                '$at/sdk.mjs',
              ]),
            },
          );
        });

        test('then nothing of it is beside the reader.', () {
          expect(
            Directory(
              '${machine.server.folder}/grok/node_modules',
            ).existsSync(),
            isFalse,
          );
        });
      });
    },
  );

  group(
    'Given the compiled server on a machine with Grok, whose registry answers 503 for Cursor\'s SDK, and a running Grok chat there of your message and its reply,',
    () {
      late void Function() mends;
      late _Machine machine;
      late int chat;

      setUp(() async {
        final registry = await SdkRegistry.start()
          ..gives('@cursor/sdk', packedSdk());
        // Each ask, as the chat's own read asks at once after one that failed.
        mends = registry.refusesUntil('@cursor/sdk', 503);
        machine = await _Machine.start(registry);
        (:chat, terminal: _) = await machine.chats([
          (
            asked: 'Count the files.',
            at: DateTime.utc(2026, 12, 21, 9),
            reply: 'There are two.',
          ),
        ]);
        await until(
          () =>
              machine.missing.lastOrNull?.singleOrNull?.contains('failed') ??
              false,
          what: 'the machine to say why the SDK didn\'t come',
        );
      });

      test(
        'when the registry gives the SDK again and you open the chat, '
        'then it tells your message and its reply, before the server tries again by itself.',
        () async {
          mends();
          await machine.app.chats.seen(chat, shows: true);
          // Its first try failed after it began, so its next comes no sooner.
          final triesAgain = machine.began.add(GrokSdk.pauseAfter(1));
          await until(
            () => machine.told(chat).length == 2,
            within: triesAgain.difference(DateTime.now()),
            what:
                'the chat\'s message and its reply, before the server\'s own try',
          );

          expect(machine.told(chat), ['Count the files.', 'There are two.']);
        },
      );
    },
  );

  group(
    'Given the compiled server on a machine with Grok, whose registry holds its answer for Cursor\'s SDK, and a Grok chat there you have open, whose agent replied to your message and exited meanwhile,',
    () {
      late void Function({int? refused}) letGo;
      late _Machine machine;
      late int chat;

      setUp(() async {
        final registry = await SdkRegistry.start()
          ..gives('@cursor/sdk', packedSdk());
        letGo = registry.holdsOnce('@cursor/sdk');
        addTearDown(letGo);
        machine = await _Machine.start(registry);
        final String terminal;
        (:chat, :terminal) = await machine.chats([
          (
            asked: 'Count the files.',
            at: DateTime.utc(2026, 12, 21, 9),
            reply: 'There are two.',
          ),
        ]);
        await machine.app.chats.seen(chat, shows: true);
        await until(() => registry.asked.isNotEmpty, what: 'the SDK asked for');
        machine.terminals.exit(terminal, exitCode: 0);
        await until(
          () => machine.rows[chat]?.stopped == AgentStop.exited,
          what: 'the chat whose agent exited',
        );
      });

      test(
        'when the registry gives the SDK, '
        'then the open chat tells your message and its reply.',
        () async {
          letGo();
          await until(
            () => machine.told(chat).length == 2,
            what: 'the chat\'s message and its reply',
          );

          expect(machine.told(chat), ['Count the files.', 'There are two.']);
        },
      );
    },
  );
}

/// The compiled server on a machine with Grok, its hc a fake core, and the
/// app paired with it, which follows its machine, its chats' rows and their
/// models as yours does; stopped after the test or group that started it
/// (mechanics only).
final class _Machine {
  _Machine._(this.server, this.terminals, this.app, this.lock, this.began);

  /// Starts it with Grok's reader and a lock that names Cursor's SDK at
  /// [registry].
  static Future<_Machine> start(SdkRegistry registry) async {
    final lock = registry.locks({'@cursor/sdk': packedSdk()});
    final root = await newScratch('grok-sdk-server');
    await writeFiles(
      root,
      {'grok': '#!/bin/sh\necho 2.0.21\n'},
      runnable: {'grok'},
    );
    await _installed(await compiledServer(), into: '$root/bundle');
    final core = await FakeHcCore.start();
    addTearDown(core.stop);
    final terminals = FakeTerminals(core);
    terminals.onRun = (address) => terminals.status(address, 'idle');
    final began = DateTime.now();
    final server = await StartedServer.start(
      executable: '$root/bundle/bin/main',
      environment: {'HC_SOCKET': core.socketPath, 'RUDDR_SHELL': '/bin/sh'},
      programs: {'grok': '$root/grok'},
      files: {
        'grok/package-lock.json': lock,
        for (final script in Directory('grok').listSync())
          if (script.path.endsWith('.mjs'))
            script.path: File(script.path).readAsStringSync(),
      },
    );
    addTearDown(server.stop);
    await Link(
      '${server.home}/.grok/runtime/test/node/bin/node',
    ).create(grokNodeAlone(), recursive: true);
    final app = Client('http://127.0.0.1:${server.port}/')
      ..authKeyProvider = PairedKey(await server.appToken);
    addTearDown(app.close);
    final machine = _Machine._(server, terminals, app, lock, began);
    for (final following in [
      app.machine.watch().listen(machine._onMachine),
      app.chats.watchList().listen(machine._onRow),
      app.chats.watchModels(null).listen(machine._onModel),
    ]) {
      addTearDown(following.cancel);
    }
    return machine;
  }

  final StartedServer server;
  final FakeTerminals terminals;

  /// The app paired with it.
  final Client app;

  /// Its reader's lock.
  final String lock;

  /// When its server was started, built before.
  final DateTime began;

  /// What the machine lacked of Grok's each time the app was told of it.
  final missing = <List<String>>[];

  /// Each chat's row as the app was last told it.
  final rows = <int, ChatListRow>{};

  final _items = <int, Map<String, ChatItem>>{};

  /// The words of chat [chatId]'s turn as the app shows it.
  List<String?> told(int chatId) => [
    for (final item in _items[chatId]?.values ?? const <ChatItem>[])
      if (item.text != null) item.text,
  ];

  /// Launches a Grok whose session holds [turns]: its chat, and its
  /// terminal.
  Future<({int chat, String terminal})> chats(List<StoredTurn> turns) async {
    final folder = await newScratch('grok-work');
    final agent = await app.agents.launch(
      LaunchRequest(kind: AgentKind.grok, cwd: folder),
    );
    final argv = (terminals.records[agent.id]!['argv']! as List).cast<String>();
    await storesTurns(
      '${server.home}/.grok/agent-host/sessions',
      argv[argv.indexOf('-s') + 1],
      turns,
    );
    return (chat: agent.chatId, terminal: agent.id);
  }

  void _onMachine(MachineEvent event) {
    if (event.machine case final machine?) {
      missing.add([
        for (final gap in machine.missing ?? const <MachineGap>[])
          if (gap.what == 'cursor-sdk') gap.words,
      ]);
    }
  }

  void _onRow(ChatListEvent event) {
    for (final row in [...?event.rows, ?event.row]) {
      rows[row.chatId] = row;
    }
  }

  void _onModel(ChatModelEvent event) {
    final chat = event.chatId;
    if (chat == null) return;
    if (event.turn ?? event.model?.turn case final turn?) {
      _items[chat] = {for (final item in turn.items) item.id: item};
    }
    final items = _items[chat] ??= {};
    for (final item in event.items ?? const <ChatItem>[]) {
      items[item.id] = item;
    }
    event.removedIds?.forEach(items.remove);
  }
}

/// Copies the bundle that holds [executable], its program at `bin`, [into]
/// a folder of its own.
Future<void> _installed(String executable, {required String into}) async {
  final bundle = File(executable).parent.parent.path;
  final copied = await Process.run('cp', ['-R', bundle, into]);
  if (copied.exitCode != 0) throw StateError('${copied.stderr}');
}
