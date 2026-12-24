@TestOn('mac-os')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/mac_presence.dart';

/// A Mac's own tools' output for what [tool] says, given [arguments].
String saidBy(String tool, List<String> arguments) =>
    Process.runSync(tool, arguments).stdout as String;

void main() {
  test(
    'Given a Mac whose Core Graphics tells a Swift program how long since its last input, '
    'when its presence is read, '
    'then it tells the same, to a few seconds.',
    () {
      final told = double.parse(
        saidBy('swift', [
          '-e',
          'import CoreGraphics; print(CGEventSource.secondsSinceLastEventType('
              '.combinedSessionState, eventType: CGEventType(rawValue: ~0)!))',
        ]),
      );

      final idle = MacPresence().idle;

      expect(idle.inSeconds, closeTo(told, 5));
    },
  );

  test('Given a Mac whose I/O registry keeps whether its screen is locked, '
      'when its presence is read, '
      'then it tells the same.', () {
    final registry = saidBy('ioreg', ['-n', 'Root', '-d', '1', '-a']);
    final locked = RegExp(
      r'<key>CGSSessionScreenIsLocked</key>\s*<true/>',
    ).hasMatch(registry);

    final presence = MacPresence();

    expect(presence.locked, locked);
  });
}
