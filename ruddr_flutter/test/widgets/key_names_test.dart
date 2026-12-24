import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/window_keys.dart';
import 'package:ruddr_flutter/src/widgets/primary_key.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart';

// The app's keys as each platform names them (navigation.md, *Doors, menus
// and keys*, rule 5; A123): Ctrl on Windows, ⌘ on macOS, from one primary
// key, in each one's own form.

/// Each of the app's keys by what it does, named as the app names it.
Map<String, String> namesOfKeys() => {
  for (final (what, key) in <(String, SingleActivator)>[
    ('new chat', Keys.newChat),
    ('find', Keys.find),
    ('rename', Keys.rename),
    ('pages', Keys.pages),
    ('decisions', Keys.decisions),
    ('threads', Keys.threads),
    ('new page', Keys.newPage),
    ('new note', Keys.newNote),
    ('address', Keys.address),
    ('close', Keys.close),
    ('reload', Keys.reload),
    ('back', Keys.back),
    ('forward', Keys.forward),
    ('stage', Keys.stage),
    ('edit queued', Keys.editQueued),
    ('send now', Keys.sendNow),
    ('mark and go', Keys.markAndGo),
    ('definition', Keys.definition),
    ('save', Keys.save),
  ])
    what: keyName(key),
};

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('Given macOS, where ⌘ is the primary key,', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.macOS);

    test('when the app\'s keys are named, '
        'then each takes ⌘ for Ctrl, written as macOS writes them.', () {
      expect(namesOfKeys(), {
        'new chat': '⌘N',
        'find': '⌘F',
        'rename': 'F2',
        'pages': '⌘1',
        'decisions': '⌘2',
        'threads': '⌘3',
        'new page': '⌘T',
        'new note': '⇧⌘N',
        'address': '⌘L',
        'close': '⌘W',
        'reload': '⌘R',
        'back': '⌥←',
        'forward': '⌥→',
        'stage': '⌘S',
        'edit queued': '↑',
        'send now': '⌘Enter',
        'mark and go': 'Space',
        'definition': 'F12',
        'save': '⌘S',
      });
    });

    test('when a click with the primary key is named, '
        'then it reads ⌘-click.', () {
      expect(primaryClickName(), '⌘-click');
    });
  });

  group('Given Windows, where Ctrl is the primary key,', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.windows);

    test('when the app\'s keys are named, '
        'then each takes Ctrl, its modifiers joined by +.', () {
      expect(namesOfKeys(), {
        'new chat': 'Ctrl+N',
        'find': 'Ctrl+F',
        'rename': 'F2',
        'pages': 'Ctrl+1',
        'decisions': 'Ctrl+2',
        'threads': 'Ctrl+3',
        'new page': 'Ctrl+T',
        'new note': 'Ctrl+Shift+N',
        'address': 'Ctrl+L',
        'close': 'Ctrl+W',
        'reload': 'Ctrl+R',
        'back': 'Alt+←',
        'forward': 'Alt+→',
        'stage': 'Ctrl+S',
        'edit queued': '↑',
        'send now': 'Ctrl+Enter',
        'mark and go': 'Space',
        'definition': 'F12',
        'save': 'Ctrl+S',
      });
    });

    test('when a click with the primary key is named, '
        'then it reads Ctrl+click.', () {
      expect(primaryClickName(), 'Ctrl+click');
    });
  });
}
