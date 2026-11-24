import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/live/owner_settings.dart';

/// What a live run puts back of the owner's Claude settings (S183;
/// tool/live/owner_settings.dart): only what its own picks wrote, and only
/// while it still holds what they wrote.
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
    'Given the owner\'s Claude settings on haiku, and a pick of the run\'s that wrote nothing in them, as Codex\'s, '
    'when the owner picks sonnet, and the run puts back what its picks wrote, '
    'then the owner\'s sonnet stays.',
    () {
      final file = settingsIn({'model': 'haiku', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))..picking();
      settings.picked();

      file.writeAsStringSync(
        '${jsonEncode({'model': 'sonnet', 'theme': 'dark'})}\n',
      );
      settings.restore();

      expect(read(file), {'model': 'sonnet', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on haiku, with no effort, and a pick of the run\'s that wrote sonnet and medium in them, '
    'when the run puts back what its picks wrote, '
    'then they are on haiku again, with no effort.',
    () {
      final file = settingsIn({'model': 'haiku', 'theme': 'dark'});
      final settings = OwnerSettings.keep(homeOf(file))..picking();
      file.writeAsStringSync(
        '${jsonEncode({'model': 'sonnet', 'theme': 'dark', 'effortLevel': 'medium'})}\n',
      );
      settings.picked();

      settings.restore();

      expect(read(file), {'model': 'haiku', 'theme': 'dark'});
    },
  );

  test(
    'Given the owner\'s Claude settings on haiku, and a pick of the run\'s that wrote sonnet in them before the run failed, unnamed, '
    'when the run puts back what its picks wrote, '
    'then they are on haiku again.',
    () {
      final file = settingsIn({'model': 'haiku'});
      final settings = OwnerSettings.keep(homeOf(file))..picking();
      file.writeAsStringSync('${jsonEncode({'model': 'sonnet'})}\n');

      settings.restore();

      expect(read(file), {'model': 'haiku'});
    },
  );

  test(
    'Given the owner\'s Claude settings on haiku, and a pick of the run\'s that wrote sonnet in them, '
    'when the owner picks opus, and the run puts back what its picks wrote, '
    'then the owner\'s opus stays.',
    () {
      final file = settingsIn({'model': 'haiku'});
      final settings = OwnerSettings.keep(homeOf(file))..picking();
      file.writeAsStringSync('${jsonEncode({'model': 'sonnet'})}\n');
      settings.picked();

      file.writeAsStringSync('${jsonEncode({'model': 'opus'})}\n');
      settings.restore();

      expect(read(file), {'model': 'opus'});
    },
  );
}
