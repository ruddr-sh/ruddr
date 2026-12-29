@TestOn('linux')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/clock_icon.dart';
import 'package:ruddr_flutter/src/shell/linux_clock_icon.dart';

import '../support/icon_bar.dart';

// Linux's icon by the clock (platform.md, *With its window closed*; A546), as
// a desktop's bar meets it over D-Bus: KDE's, Ubuntu's and others' show one,
// and Fedora's GNOME shows none.

/// How long a wait here takes before it fails: one that hangs, on a machine
/// that's busy.
const hangs = Duration(minutes: 1);

/// Once the desktop has told [icon] that it shows icons, or no more.
Future<void> told(LinuxClockIcon icon, {required bool shows}) async {
  if (icon.shows.value == shows) return;
  final said = Completer<void>();
  void look() {
    if (icon.shows.value == shows && !said.isCompleted) said.complete();
  }

  icon.shows.addListener(look);
  await said.future.timeout(hangs);
  icon.shows.removeListener(look);
}

void main() {
  group(
    'Given a desktop that shows icons in its bar, and Ruddr waiting there,',
    () {
      late IconBar bar;
      late LinuxClockIcon icon;

      setUp(() async {
        bar = await IconBar.start(shows: true);
        icon = LinuxClockIcon(session: bar.session);
        await told(icon, shows: true);
        await icon.put(pause: 'Pause all');
      });

      test('when the bar reads its icon, '
          'then it is called Ruddr.', () async {
        final title = await bar.title();

        expect(title, 'Ruddr');
      });

      test(
        'when the bar opens its menu, '
        'then it reads Open Ruddr, Pause all and Quit Ruddr, a line between each.',
        () async {
          final menu = await bar.menu();

          expect(menu, ['Open Ruddr', '-', 'Pause all', '-', 'Quit Ruddr']);
        },
      );

      test('when every agent has paused and the bar opens its menu, '
          'then its second row reads Resume all.', () async {
        await icon.put(pause: 'Resume all');
        final menu = await bar.menu();

        expect(menu, ['Open Ruddr', '-', 'Resume all', '-', 'Quit Ruddr']);
      });

      test(
        'when you click it, '
        'then Ruddr opens, its window holding the token of your click.',
        () async {
          final picked = icon.picked.first.timeout(hangs);
          await bar.click(token: 'a-click');
          final pick = await picked;

          expect(pick, ClockPick.open);
          expect(bar.tokens, ['a-click']);
        },
      );

      test('when you pick Quit Ruddr, '
          'then Ruddr hears it.', () async {
        final picked = icon.picked.first.timeout(hangs);
        await bar.pick('Quit Ruddr');
        final pick = await picked;

        expect(pick, ClockPick.quit);
      });

      test('when you pick its second row, '
          'then Ruddr hears it.', () async {
        final picked = icon.picked.first.timeout(hangs);
        await bar.pick('Pause all');
        final pick = await picked;

        expect(pick, ClockPick.pause);
      });

      test('when the window opens again and takes it away, '
          'then the bar shows none.', () async {
        await icon.take();
        final icons = await bar.icons();

        expect(icons, isEmpty);
      });

      test(
        'when the screen locks and unlocks, which takes the bar away and brings it back, '
        'then the bar shows it again.',
        () async {
          await bar.goes();
          await told(icon, shows: false);
          await bar.comes();
          await told(icon, shows: true);
          final icons = await bar.icons();

          expect(icons, hasLength(1));
        },
      );

      test("when another program takes the bar's place, never seen gone, "
          'then it shows Ruddr too.', () async {
        final registered = bar.registers.timeout(hangs);
        await bar.comes();
        await registered;
        final icons = await bar.icons();

        expect(icons, hasLength(1));
      });
    },
  );

  test('Given a desktop that shows icons in its bar, '
      'when Ruddr starts with its window closed and waits there at once, '
      'then the bar shows its icon.', () async {
    final bar = await IconBar.start(shows: true);

    await LinuxClockIcon(session: bar.session).put(pause: 'Pause all');
    final icons = await bar.icons();

    expect(icons, hasLength(1));
  });

  test("Given a desktop that shows none, as Fedora's GNOME, "
      'when Ruddr would wait by its clock, '
      'then the desktop takes no icon.', () async {
    final bar = await IconBar.start(shows: false);
    final icon = LinuxClockIcon(session: bar.session);

    final taken = await icon.put(pause: 'Pause all');

    expect(
      (shows: icon.shows.value, taken: taken),
      (shows: false, taken: false),
    );
  });
}
