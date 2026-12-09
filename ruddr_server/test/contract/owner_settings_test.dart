import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/live/owner_settings.dart';

/// What a live run puts back of the owner's Claude settings (S183;
/// tool/live/owner_settings.dart): only the key each of its picks names,
/// and only while it still holds what the pick picked (S390).
void main() {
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

  test(
    'Given the owner\'s Claude settings on haiku, and a run\'s "/model gpt-6-luna --reasoning=medium" that wrote nothing in them, as Codex\'s, '
    'when the owner picks sonnet, and the run puts back what its picks wrote, '
    'then the owner\'s sonnet stays.',
    () {
      final file = settingsIn({'model': 'haiku', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model gpt-6-luna --reasoning=medium');
      settings.picked();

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
      settings.picked();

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
      settings.picked();

      file.writeAsStringSync('${jsonEncode({'model': 'opus'})}\n');
      settings.restore();

      expect(read(file), {'model': 'opus'});
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet, and a probe\'s message "Reply with the word first." typed into Claude, '
    'when the owner picks opus in another session before the probe\'s agent rests, and the probe notes its picks at the rest and puts back what they wrote, '
    'then the owner\'s opus stays (S390).',
    () {
      final file = settingsIn({'model': 'sonnet', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('Reply with the word first.');

      file.writeAsStringSync(
        '${jsonEncode({'model': 'opus', 'theme': 'dark'})}\n',
      );
      settings.picked();
      settings.restore();

      expect(read(file), {'model': 'opus', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet at high effort, and a probe\'s "/effort low" typed into Claude, which wrote low in them, '
    'when the owner picks opus in another session before the probe\'s agent rests, and the probe notes its picks at the rest and puts back what they wrote, '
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
      settings.picked();
      settings.restore();

      expect(read(file), {
        'model': 'opus',
        'effortLevel': 'high',
        'theme': 'dark',
      });
    },
  );

  test(
    'Given the owner\'s Claude settings at high effort, and a probe\'s "/effort low" typed into Claude, which wrote low in them, noted at its agent\'s rest, '
    'when the owner picks max effort in another session, and the probe puts back what its picks wrote, '
    'then the owner\'s max stays (S390 round 4\'s ruling).',
    () {
      final file = settingsIn({'effortLevel': 'high', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))..typing('/effort low');
      file.writeAsStringSync(
        '${jsonEncode({'effortLevel': 'low', 'theme': 'dark'})}\n',
      );
      settings.picked();

      file.writeAsStringSync(
        '${jsonEncode({'effortLevel': 'max', 'theme': 'dark'})}\n',
      );
      settings.restore();

      expect(read(file), {'effortLevel': 'max', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet, and a probe\'s "/model" typed into Claude, whose menu it answered with haiku, which wrote haiku in them, '
    'when the probe notes its picks at the rest and puts back what they wrote, '
    'then they are on sonnet again (S390 round 4\'s ruling).',
    () {
      final file = settingsIn({'model': 'sonnet', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))..typing('/model');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'haiku', 'theme': 'dark'})}\n',
      );

      settings.picked();
      settings.restore();

      expect(read(file), {'model': 'sonnet', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on sonnet, and a probe\'s "/model claude-haiku-5-5" typed into Claude, which wrote claude-haiku-5-5 in them, '
    'when the probe notes its picks at the rest and puts back what they wrote, '
    'then they are on sonnet again (S390).',
    () {
      final file = settingsIn({'model': 'sonnet', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))
        ..typing('/model claude-haiku-5-5');
      file.writeAsStringSync(
        '${jsonEncode({'model': 'claude-haiku-5-5', 'theme': 'dark'})}\n',
      );

      settings.picked();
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
}
