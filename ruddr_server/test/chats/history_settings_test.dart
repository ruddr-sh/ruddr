import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/history_expiry.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/settings_io.dart';

void main() {
  late Directory home;
  late File settings;
  late HistoryExpiry history;
  late List<String> messages;

  setUp(() async {
    home = await Directory.systemTemp.createTemp('history-home.');
    await Directory('${home.path}/.claude').create();
    settings = File('${home.path}/.claude/settings.json');
    messages = [];
    history = HistoryExpiry(
      home: home.path,
      transcripts: TranscriptService(
        gateway: HcGateway(
          socketPath: '${home.path}/never-connected.sock',
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
        ),
        withSession: <T>(_) => throw StateError('settings never query chats'),
        chatOf: (_) => null,
        addressOf: (_) => null,
      ),
      chatOf: (_) => null,
      log: messages.add,
    );
  });

  tearDown(() async {
    await history.close();
    await home.delete(recursive: true);
  });

  group('Given Claude settings that keep transcripts 90 days,', () {
    setUp(() => settings.writeAsString('{"cleanupPeriodDays": 90}'));

    test(
      'when the server starts reading settings, '
      'then the retention period is 90 days.',
      () async {
        await history.start();

        expect(history.periodOf(AgentKind.claude), const Duration(days: 90));
      },
    );
  });

  group('Given Claude settings with no cleanupPeriodDays,', () {
    setUp(() => settings.writeAsString('{"model": "opus"}'));

    test(
      'when the server starts reading settings, '
      'then the retention period defaults to 30 days.',
      () async {
        await history.start();

        expect(history.periodOf(AgentKind.claude), const Duration(days: 30));
      },
    );
  });

  group('Given Claude settings containing incomplete JSON,', () {
    setUp(() => settings.writeAsString('{"cleanupPeriodDays": 90'));

    test(
      'when the server starts reading settings, '
      'then the retention period defaults to 30 days.',
      () async {
        await history.start();

        expect(history.periodOf(AgentKind.claude), const Duration(days: 30));
      },
    );
  });

  group('Given Claude settings with a word for cleanupPeriodDays,', () {
    setUp(() => settings.writeAsString('{"cleanupPeriodDays": "ninety"}'));

    test(
      'when the server starts reading settings, '
      'then the retention period defaults to 30 days.',
      () async {
        await history.start();

        expect(history.periodOf(AgentKind.claude), const Duration(days: 30));
      },
    );
  });

  group('Given Claude settings with a negative cleanupPeriodDays,', () {
    setUp(() => settings.writeAsString('{"cleanupPeriodDays": -1}'));

    test(
      'when the server starts reading settings, '
      'then the retention period defaults to 30 days.',
      () async {
        await history.start();

        expect(history.periodOf(AgentKind.claude), const Duration(days: 30));
      },
    );
  });

  group('Given Claude settings that are not UTF-8,', () {
    setUp(() => settings.writeAsBytes([0xff, 0xfe]));

    test(
      'when the server starts reading settings, '
      'then the retention period defaults to 30 days.',
      () async {
        await history.start();

        expect(history.periodOf(AgentKind.claude), const Duration(days: 30));
      },
    );
  });

  group('Given a directory where Claude settings.json should be,', () {
    setUp(() => Directory(settings.path).create());

    test(
      'when the server starts reading settings, '
      'then the unreadable settings default to 30 days.',
      () async {
        await history.start();

        expect(history.periodOf(AgentKind.claude), const Duration(days: 30));
      },
    );
  });

  group('Given malformed settings containing a private marker,', () {
    late List<int> before;
    late DateTime written;

    setUp(() async {
      await settings.writeAsString('{"private": "scratch-secret-marker",');
      await settings.setLastModified(DateTime.utc(2026, 10, 1));
      before = await settings.readAsBytes();
      written = await settings.lastModified();
    });

    group('when the server starts reading settings,', () {
      late List<int> after;
      late DateTime writtenAfter;
      late List<String> logs;

      setUp(() async {
        await history.start();
        after = await settings.readAsBytes();
        writtenAfter = await settings.lastModified();
        logs = List.of(messages);
      });

      test('then its diagnostic contains none of the file contents.', () {
        expect(logs.join('\n'), isNot(contains('scratch-secret-marker')));
        expect(logs.join('\n'), isNot(contains('"private"')));
      });

      test('then the settings bytes and modification time stay untouched.', () {
        expect(after, before);
        expect(writtenAfter, written);
      });
    });
  });

  group(
    'Given Claude settings beside private projects and other settings files,',
    () {
      late SettingsIo io;
      late StreamController<FileSystemEvent> changes;

      setUp(() async {
        await settings.writeAsString('{"cleanupPeriodDays": 90}');
        await Directory(
          '${home.path}/.claude/projects/project/session',
        ).create(recursive: true);
        await File(
          '${home.path}/.claude/settings.local.json',
        ).writeAsString('scratch-private');
        changes = StreamController<FileSystemEvent>.broadcast(sync: true);
        io = SettingsIo()..events = changes.stream;
        addTearDown(changes.close);
        await io.run(history.start);
      });

      group('when unrelated watch events arrive before a settings change,', () {
        late List<String> reads;
        late List<({String path, bool recursive})> watches;
        late Duration? period;

        setUp(() async {
          changes.add(
            FileSystemModifyEvent(
              '${home.path}/.claude/settings.local.json',
              false,
              true,
            ),
          );
          changes.add(
            FileSystemModifyEvent(
              '${home.path}/.claude/projects/project/session/private.jsonl',
              false,
              true,
            ),
          );
          await settings.writeAsString('{"cleanupPeriodDays": 60}');
          changes.add(FileSystemModifyEvent(settings.path, false, true));
          await until(
            () =>
                history.periodOf(AgentKind.claude) == const Duration(days: 60),
          );
          reads = List.of(io.reads);
          watches = List.of(io.watches);
          period = history.periodOf(AgentKind.claude);
        });

        test(
          'then only settings.json was read and its new period took effect.',
          () {
            expect(reads, isNotEmpty);
            expect(reads.toSet(), {settings.path});
            expect(period, const Duration(days: 60));
          },
        );

        test('then the only watch is shallow on the Claude folder.', () {
          expect(watches, [(path: '${home.path}/.claude', recursive: false)]);
        });
      });
    },
  );

  group(
    'Given a watched 90-day setting and a 60-day read that has not returned,',
    () {
      late SettingsIo io;
      late StreamController<FileSystemEvent> changes;
      late Completer<void> release;

      setUp(() async {
        await settings.writeAsString('{"cleanupPeriodDays": 90}');
        changes = StreamController<FileSystemEvent>.broadcast(sync: true);
        io = SettingsIo()..events = changes.stream;
        addTearDown(changes.close);
        await io.run(history.start);
        release = Completer<void>();
        addTearDown(() {
          if (!release.isCompleted) release.complete();
        });
        final captured = Completer<void>();
        io.afterRead = (text) async {
          if (text == '{"cleanupPeriodDays": 60}') {
            if (!captured.isCompleted) captured.complete();
            await release.future;
          }
          return text;
        };
        await settings.writeAsString('{"cleanupPeriodDays": 60}');
        changes.add(FileSystemModifyEvent(settings.path, false, true));
        await untilDone(captured.future, 'the 60-day read');
      });

      test(
        'when 120 days replaces it before the older read returns, '
        'then the latest setting remains in effect.',
        () async {
          await settings.writeAsString('{"cleanupPeriodDays": 120}');
          changes.add(FileSystemModifyEvent(settings.path, false, true));
          // Metadata and reads complete through microtasks in this fixture.
          // Drain them before releasing the old value; no wall-clock race.
          await Future<void>.delayed(Duration.zero);
          release.complete();
          await Future<void>.delayed(Duration.zero);
          final period = history.periodOf(AgentKind.claude);

          expect(period, const Duration(days: 120));
        },
      );
    },
  );

  test(
    'Given Claude settings that keep transcripts 90 days, '
    'when the server stops as it starts reading them, '
    'then it watches nothing (S930).',
    () async {
      await settings.writeAsString('{"cleanupPeriodDays": 90}');
      final changes = StreamController<FileSystemEvent>.broadcast(sync: true);
      addTearDown(changes.close);
      final io = SettingsIo()..events = changes.stream;
      final starting = io.run(history.start);
      await history.close();
      await starting;

      expect(changes.hasListener, isFalse);
    },
  );
}
