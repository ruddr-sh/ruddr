import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/live/owner_settings.dart';
import '../hc/support/waits.dart';
import '../support/kernel_programs.dart';
import '../support/scratch_files.dart' show newScratch;

/// What a live run puts back of the owner's Claude settings (S183;
/// tool/live/owner_settings.dart): only the settings each of its picks
/// writes, an `/effort` the one saved for its session's model too (S710),
/// and only while they still hold what the pick picked (S390), back to what
/// they held just before the run's latest pick of them (S402), whatever
/// ends the run (S710).
void main() {
  /// The run of one pick as a program ([_run]).
  late String program;

  setUpAll(() async {
    final folder = await newScratch('keeps');
    final script = File('$folder/run.dart');
    await script.writeAsString(_run);
    program = await kernelProgram(
      script.path,
      packages: '.dart_tool/package_config.json',
      folder: folder,
    );
  });

  /// A scratch home, gone after the test, whose Claude settings are
  /// [settings].
  File settingsIn(Map<String, Object?> settings) {
    final home = Directory.systemTemp.createTempSync('owner.');
    addTearDown(() => home.deleteSync(recursive: true));
    return File('${home.path}/.claude/settings.json')
      ..createSync(recursive: true)
      ..writeAsStringSync('${jsonEncode(settings)}\n');
  }

  Map<String, Object?> read(File file) =>
      (jsonDecode(file.readAsStringSync()) as Map).cast();

  String homeOf(File settings) => settings.parent.parent.path;

  /// The run started on [file]'s home, once its pick has written [written]
  /// there; [ending] is what its agents do as it ends them.
  Future<Process> picked(
    File file, {
    required Map<String, Object?> written,
    required String ending,
  }) async {
    final run = await Process.start(Platform.resolvedExecutable, [
      program,
      homeOf(file),
      jsonEncode(written),
      ending,
    ]);
    addTearDown(() => run.kill(ProcessSignal.sigkill));
    final said = run.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .asBroadcastStream();
    await untilDone(
      said.firstWhere((line) => line == 'picked'),
      'the run\'s pick to be written',
    );
    return run;
  }

  test(
    'Given the owner\'s Claude settings on haiku, and a run\'s "/model gpt-6-luna --reasoning=medium" that wrote nothing in them, as Codex\'s, '
    'when the owner picks sonnet, and the run puts back what its picks wrote, '
    'then the owner\'s sonnet stays.',
    () {
      final file = settingsIn({'model': 'haiku', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model gpt-6-luna --reasoning=medium');

      file.writeAsStringSync(
        '${jsonEncode({'model': 'sonnet', 'theme': 'dark'})}\n',
      );
      settings.restore();

      expect(read(file), {'model': 'sonnet', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on haiku, with no effort, and a run\'s "/model sonnet" and "/effort medium", which wrote sonnet and medium in them, '
    'when the run puts back what its picks wrote, '
    'then they are on haiku again, with no effort.',
    () {
      final file = settingsIn({'model': 'haiku', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model sonnet')
        ..typing('/effort medium');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'sonnet', 'theme': 'dark', 'effortLevel': 'medium'})}\n',
      );

      settings.restore();

      expect(read(file), {'model': 'haiku', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on haiku, and a run\'s "/model sonnet" that wrote sonnet in them before the run failed, unnoted, '
    'when the run puts back what its picks wrote, '
    'then they are on haiku again.',
    () {
      final file = settingsIn({'model': 'haiku'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model sonnet');
      file.writeAsStringSync('${jsonEncode({'model': 'sonnet'})}\n');

      settings.restore();

      expect(read(file), {'model': 'haiku'});
    },
  );

  test(
    'Given the owner\'s Claude settings on haiku, and a run\'s "/model sonnet" that wrote sonnet in them, '
    'when the owner picks opus, and the run puts back what its picks wrote, '
    'then the owner\'s opus stays.',
    () {
      final file = settingsIn({'model': 'haiku'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model sonnet');
      file.writeAsStringSync('${jsonEncode({'model': 'sonnet'})}\n');

      file.writeAsStringSync('${jsonEncode({'model': 'opus'})}\n');
      settings.restore();

      expect(read(file), {'model': 'opus'});
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet, and a probe\'s message "Reply with the word first." typed into Claude, '
    'when the owner picks opus in another session before the probe\'s agent rests, and the probe puts back what its picks wrote, '
    'then the owner\'s opus stays (S390).',
    () {
      final file = settingsIn({'model': 'sonnet', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('Reply with the word first.');

      file.writeAsStringSync(
        '${jsonEncode({'model': 'opus', 'theme': 'dark'})}\n',
      );
      settings.restore();

      expect(read(file), {'model': 'opus', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet at high effort, and a probe\'s "/effort low" typed into Claude, which wrote low in them, '
    'when the owner picks opus in another session before the probe\'s agent rests, and the probe puts back what its picks wrote, '
    'then the owner\'s opus stays, at high effort again (S390 round 4\'s ruling).',
    () {
      final file = settingsIn({
        'model': 'sonnet',
        'effortLevel': 'high',
        'theme': 'dark',
      });
      final settings = OwnerSettings.keep(homeOf(file))..typing('/effort low');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'sonnet', 'effortLevel': 'low', 'theme': 'dark'})}\n',
      );

      file.writeAsStringSync(
        '${jsonEncode({'model': 'opus', 'effortLevel': 'low', 'theme': 'dark'})}\n',
      );
      settings.restore();

      expect(read(file), {
        'model': 'opus',
        'effortLevel': 'high',
        'theme': 'dark',
      });
    },
  );

  test(
    'Given the owner\'s Claude settings at high effort, and a probe\'s "/effort low" typed into Claude, which wrote low in them, '
    'when the owner picks max effort in another session, and the probe puts back what its picks wrote, '
    'then the owner\'s max stays (S390 round 4\'s ruling).',
    () {
      final file = settingsIn({'effortLevel': 'high', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))..typing('/effort low');
      file.writeAsStringSync(
        '${jsonEncode({'effortLevel': 'low', 'theme': 'dark'})}\n',
      );

      file.writeAsStringSync(
        '${jsonEncode({'effortLevel': 'max', 'theme': 'dark'})}\n',
      );
      settings.restore();

      expect(read(file), {'effortLevel': 'max', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet, and a probe\'s "/model" typed into Claude, whose menu its keys answered with haiku, naming it, which wrote haiku in them, '
    'when the probe puts back what its picks wrote, '
    'then they are on sonnet again (S390 round 4\'s ruling).',
    () {
      final file = settingsIn({'model': 'sonnet', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model')
        ..choosing('haiku');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'haiku', 'theme': 'dark'})}\n',
      );

      settings.restore();

      expect(read(file), {'model': 'sonnet', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet, and a probe\'s "/model claude-haiku-5-5" typed into Claude, which wrote claude-haiku-5-5 in them, '
    'when the probe puts back what its picks wrote, '
    'then they are on sonnet again (S390).',
    () {
      final file = settingsIn({'model': 'sonnet', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model claude-haiku-5-5');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'claude-haiku-5-5', 'theme': 'dark'})}\n',
      );

      settings.restore();

      expect(read(file), {'model': 'sonnet', 'theme': 'dark'});
    },
  );

  test(
    'Given lines a probe types into Claude: "/model claude-haiku-5-5", "/model", "/effort low", "Reply with the word first." and "/compact", '
    'when each is asked whether it picks, '
    'then the /model and /effort ones do, with their choice or without, and the message and /compact don\'t (S390).',
    () {
      final typed = [
        '/model claude-haiku-5-5',
        '/model',
        '/effort low',
        'Reply with the word first.',
        '/compact',
      ];

      final picks = [for (final line in typed) OwnerSettings.picks(line)];

      expect(picks, [true, true, true, false, false]);
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet, and a probe\'s "/model" typed into Claude, whose menu its keys answered with haiku, naming it, which wrote haiku in them, '
    'when the owner picks opus in another session before the probe\'s agent rests, and the probe puts back what its picks wrote, '
    'then the owner\'s opus stays (S402).',
    () {
      final file = settingsIn({'model': 'sonnet', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model')
        ..choosing('haiku');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'haiku', 'theme': 'dark'})}\n',
      );

      file.writeAsStringSync(
        '${jsonEncode({'model': 'opus', 'theme': 'dark'})}\n',
      );
      settings.restore();

      expect(read(file), {'model': 'opus', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on haiku, a run\'s "/model sonnet", which wrote sonnet in them, the owner\'s pick of opus in another session, and the run\'s "/model sonnet" again at its switch, which wrote sonnet, '
    'when the run puts back what its picks wrote, '
    'then they are on the owner\'s opus again (S402).',
    () {
      final file = settingsIn({'model': 'haiku', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model sonnet');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'sonnet', 'theme': 'dark'})}\n',
      );
      file.writeAsStringSync(
        '${jsonEncode({'model': 'opus', 'theme': 'dark'})}\n',
      );
      settings.typing('/model sonnet');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'sonnet', 'theme': 'dark'})}\n',
      );

      settings.restore();

      expect(read(file), {'model': 'opus', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on haiku, and a run\'s "/model sonnet" and then its "/model claude-haiku-5-5", each written in them, '
    'when the run puts back what its picks wrote, '
    'then they are on haiku again, its own first pick passed over (S402).',
    () {
      final file = settingsIn({'model': 'haiku', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model sonnet');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'sonnet', 'theme': 'dark'})}\n',
      );
      settings.typing('/model claude-haiku-5-5');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'claude-haiku-5-5', 'theme': 'dark'})}\n',
      );

      settings.restore();

      expect(read(file), {'model': 'haiku', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet, and a probe\'s "/model" typed into Claude, the owner picking opus in another session while its menu is open, '
    'when the probe\'s keys answer the menu with haiku, naming it, which wrote haiku in them, and the probe puts back what its picks wrote, '
    'then the owner\'s opus stays, the value just before the probe\'s pick (S402).',
    () {
      final file = settingsIn({'model': 'sonnet', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))..typing('/model');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'opus', 'theme': 'dark'})}\n',
      );

      settings.choosing('haiku');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'haiku', 'theme': 'dark'})}\n',
      );
      settings.restore();

      expect(read(file), {'model': 'opus', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet, and a probe\'s "/model" typed into Claude, whose menu its keys only moved in, naming no pick, '
    'when the owner picks opus in another session, and the probe puts back what its picks wrote, '
    'then the owner\'s opus stays, with a line saying the menu named no pick (S402).',
    () {
      final file = settingsIn({'model': 'sonnet', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))..typing('/model');

      file.writeAsStringSync(
        '${jsonEncode({'model': 'opus', 'theme': 'dark'})}\n',
      );
      final said = settings.restore();

      expect(
        [read(file), said],
        [
          {'model': 'opus', 'theme': 'dark'},
          [
            '~/.claude/settings.json: model changed since the run opened its menu, which named no pick: left as it is',
          ],
        ],
      );
    },
  );

  test(
    'Given the owner\'s Claude settings on haiku, a run\'s "/model sonnet", which wrote sonnet in them, and then its "/model" typed into Claude, whose menu it closed with no pick, '
    'when the run puts back what its picks wrote, '
    'then they are on haiku again (S402).',
    () {
      final file = settingsIn({'model': 'haiku', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model sonnet');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'sonnet', 'theme': 'dark'})}\n',
      );
      settings.typing('/model');

      settings.restore();

      expect(read(file), {'model': 'haiku', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet, and a probe\'s "/model" typed into Claude, whose menu its keys answered with its default, naming it, which took the model out of them, '
    'when the probe puts back what its picks wrote, '
    'then they are on sonnet again (S402).',
    () {
      final file = settingsIn({'model': 'sonnet', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model')
        ..choosing(null);
      file.writeAsStringSync('${jsonEncode({'theme': 'dark'})}\n');

      settings.restore();

      expect(read(file), {'model': 'sonnet', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on opus at high effort, a probe\'s "/model" typed into Claude in terminal A, its menu open, and its "/effort low" typed in terminal B, which wrote low in them, '
    'when the probe\'s keys in A answer its menu with sonnet, naming it, which wrote sonnet in them, and the probe puts back what its picks wrote, '
    'then they are on opus at high effort again, B\'s line leaving A\'s menu open (S402).',
    () {
      final file = settingsIn({'model': 'opus', 'effortLevel': 'high'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model', at: 'A')
        ..typing('/effort low', at: 'B');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'opus', 'effortLevel': 'low'})}\n',
      );

      settings.choosing('sonnet', at: 'A');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'sonnet', 'effortLevel': 'low'})}\n',
      );
      settings.restore();

      expect(read(file), {'model': 'opus', 'effortLevel': 'high'});
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet, and a probe\'s "/model" typed into Claude in terminal A and in terminal B, A\'s menu answered with haiku, naming it, which wrote haiku in them, and B\'s menu naming no pick, '
    'when claude-haiku-5-5 is written in them, and the probe puts back what its picks wrote, '
    'then claude-haiku-5-5 is left, with a line saying a menu named no pick (S402).',
    () {
      final file = settingsIn({'model': 'sonnet', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model', at: 'A')
        ..typing('/model', at: 'B')
        ..choosing('haiku', at: 'A');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'haiku', 'theme': 'dark'})}\n',
      );

      file.writeAsStringSync(
        '${jsonEncode({'model': 'claude-haiku-5-5', 'theme': 'dark'})}\n',
      );
      final said = settings.restore();

      expect(
        [read(file), said],
        [
          {'model': 'claude-haiku-5-5', 'theme': 'dark'},
          [
            '~/.claude/settings.json: model changed since the run opened its menu, which named no pick: left as it is',
          ],
        ],
      );
    },
  );

  test(
    'Given the owner\'s Claude settings on opus, with an effort saved for Opus 5.6 alone, and a run\'s "/model claude-sonnet-5-5" and "/effort medium", which wrote claude-sonnet-5-5 in them and medium for Sonnet 5.5, '
    'when the run puts back what its picks wrote, '
    'then they are on opus again, with nothing saved for Sonnet 5.5 (S710).',
    () {
      final owners = {
        'model': 'opus',
        'effortLevel': 'xhigh',
        'modelSettings': {
          'claude-opus-5-6': {'effortLevel': 'xhigh'},
        },
      };
      final file = settingsIn(owners);
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model claude-sonnet-5-5')
        ..typing('/effort medium');
      file.writeAsStringSync(
        '${jsonEncode({
          'model': 'claude-sonnet-5-5',
          'effortLevel': 'xhigh',
          'modelSettings': {
            'claude-opus-5-6': {'effortLevel': 'xhigh'},
            'claude-sonnet-5-5': {'effortLevel': 'medium'},
          },
        })}\n',
      );

      settings.restore();

      expect(read(file), owners);
    },
  );

  test(
    'Given the owner\'s Claude settings with nothing saved for any model, and a run\'s "/effort low" typed into Claude on Haiku 5.5, which wrote low for Haiku 5.5 in them, '
    'when the run puts back what its picks wrote, '
    'then they hold nothing for any model again (S710).',
    () {
      final file = settingsIn({'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..runs('claude-haiku-5-5')
        ..typing('/effort low');
      file.writeAsStringSync(
        '${jsonEncode({
          'theme': 'dark',
          'modelSettings': {
            'claude-haiku-5-5': {'effortLevel': 'low'},
          },
        })}\n',
      );

      settings.restore();

      expect(read(file), {'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings with high effort saved for Haiku 5.5, and a run\'s "/effort low" typed into Claude on Haiku 5.5, which wrote low for it in them, '
    'when the owner saves an auto-compact window for Haiku 5.5 in another session, and the run puts back what its picks wrote, '
    'then Haiku 5.5 is at high again, and the owner\'s window stays (S710).',
    () {
      final file = settingsIn({
        'modelSettings': {
          'claude-haiku-5-5': {'effortLevel': 'high'},
        },
      });
      final settings = OwnerSettings.keep(homeOf(file))
        ..runs('claude-haiku-5-5')
        ..typing('/effort low');

      file.writeAsStringSync(
        '${jsonEncode({
          'modelSettings': {
            'claude-haiku-5-5': {'effortLevel': 'low', 'autoCompactWindow': 300000},
          },
        })}\n',
      );
      settings.restore();

      expect(read(file), {
        'modelSettings': {
          'claude-haiku-5-5': {
            'effortLevel': 'high',
            'autoCompactWindow': 300000,
          },
        },
      });
    },
  );

  test(
    'Given the owner\'s Claude settings with nothing saved for any model, and a run\'s "/effort low" typed into Claude on Haiku 5.5, which wrote low for it in them, '
    'when the owner picks max effort on Haiku 5.5 in another session, and the run puts back what its picks wrote, '
    'then the owner\'s max stays (S710).',
    () {
      final file = settingsIn({'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..runs('claude-haiku-5-5')
        ..typing('/effort low');
      final owners = {
        'theme': 'dark',
        'modelSettings': {
          'claude-haiku-5-5': {'effortLevel': 'max'},
        },
      };

      file.writeAsStringSync('${jsonEncode(owners)}\n');
      settings.restore();

      expect(read(file), owners);
    },
  );

  test(
    'Given the owner\'s Claude settings on opus, and a run whose "/model claude-sonnet-5-5" wrote claude-sonnet-5-5 in them, '
    'when the run fails, '
    'then they are on opus again, and its failure is told (S710).',
    () async {
      final file = settingsIn({'model': 'opus'});
      final settings = OwnerSettings.keep(homeOf(file));
      Object? failed;

      try {
        await settings.around(
          () async {
            settings.typing('/model claude-sonnet-5-5');
            file.writeAsStringSync(
              '${jsonEncode({'model': 'claude-sonnet-5-5'})}\n',
            );
            throw StateError('never came: its rest');
          },
          stop: () async {},
          note: (_) {},
        );
      } on StateError catch (error) {
        failed = error.message;
      }

      expect(
        [read(file), failed],
        [
          {'model': 'opus'},
          'never came: its rest',
        ],
      );
    },
  );

  group(
    'Given the owner\'s Claude settings on opus, and a run going on whose "/model claude-sonnet-5-5" wrote claude-sonnet-5-5 in them, which its Claude writes again as it is ended,',
    () {
      late File file;
      late Process run;

      setUp(() async {
        file = settingsIn({'model': 'opus', 'theme': 'dark'});
        run = await picked(
          file,
          written: {'model': 'claude-sonnet-5-5', 'theme': 'dark'},
          ending: 'write',
        );
      });

      test(
        'when Ctrl-C ends it, '
        'then they are on opus again, and it ended as Ctrl-C ends a program (S710).',
        () async {
          run.kill(ProcessSignal.sigint);
          final code = await untilDone(run.exitCode, 'the run to end');

          expect(
            [read(file), code],
            [
              {'model': 'opus', 'theme': 'dark'},
              130,
            ],
          );
        },
      );

      test(
        'when a stop ends it, '
        'then they are on opus again, and it ended as a stop ends a program (S710).',
        () async {
          run.kill(ProcessSignal.sigterm);
          final code = await untilDone(run.exitCode, 'the run to end');

          expect(
            [read(file), code],
            [
              {'model': 'opus', 'theme': 'dark'},
              143,
            ],
          );
        },
      );
    },
  );

  test(
    'Given the owner\'s Claude settings on opus, and a run going on whose "/model claude-sonnet-5-5" wrote claude-sonnet-5-5 in them, whose agents never end, '
    'when a stop ends it, '
    'then they are on opus again before it ended (S850).',
    () async {
      final file = settingsIn({'model': 'opus', 'theme': 'dark'});
      final run = await picked(
        file,
        written: {'model': 'claude-sonnet-5-5', 'theme': 'dark'},
        ending: 'hang',
      );

      run.kill(ProcessSignal.sigterm);
      await untilDone(
        run.stderr
            .transform(utf8.decoder)
            .firstWhere((said) => said.contains('put back model')),
        'the run to put them back',
      );

      expect(read(file), {'model': 'opus', 'theme': 'dark'});
    },
  );
}

/// A run of one pick, "/model claude-sonnet-5-5", as a program: in the
/// home its first argument names, whose settings its Claude writes as its
/// second does, once it picks, and once more as it is ended, or, its third
/// `hang`, never ends (mechanics only).
final _run =
    '''
import 'dart:async';
import 'dart:io';

import '${Directory.current.path}/tool/live/owner_settings.dart';

Future<void> main(List<String> args) async {
  final [home, written, ending] = args;
  Future<void> writes() =>
      File('\$home/.claude/settings.json').writeAsString('\$written\\n');
  final settings = OwnerSettings.keep(home);
  await settings.around(
    () async {
      settings.typing('/model claude-sonnet-5-5');
      await writes();
      stdout.writeln('picked');
      await Completer<void>().future;
    },
    stop: ending == 'hang' ? () => Completer<void>().future : writes,
    note: stderr.writeln,
  );
}
''';
