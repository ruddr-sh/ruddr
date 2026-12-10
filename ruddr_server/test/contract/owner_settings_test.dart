import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/live/owner_settings.dart';

/// What a live run puts back of the owner's Claude settings (S183;
/// tool/live/owner_settings.dart): only the key each of its picks names,
/// and only while it still holds what the pick picked (S390), back to what
/// it held just before the run's latest pick of it (S402).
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
}
