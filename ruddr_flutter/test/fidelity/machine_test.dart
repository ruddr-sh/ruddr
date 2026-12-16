import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/threads.dart' show restOn;

/// The shell page's chats with Search's thread, and [machine].
FakeBackend pageBackend(Machine machine) => FakeBackend(
  chats: ChatState.chats,
  threads: {ChatState.search.id: ChatState.searchThread},
  machine: machine,
);

/// Starts the app as a desktop drawing on the page's chats and [machine],
/// with [overrides], as what this device kept, and opens Search, as the
/// page's chat and machine states draw it.
Future<void> showSearchWithMachine(
  WidgetTester tester,
  Machine machine, {
  List<Override> overrides = const [],
}) async {
  await showDesktop(tester, pageBackend(machine), overrides: overrides);
  openChat(tester, ChatState.search.id);
  // Design pages' agent works and its avatar never comes to rest, so the
  // capture waits out the rest's motion instead.
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The shell page's chats at rest, its projects, and design page 24's
/// [machine] with where its [disk] goes.
FakeBackend page24Backend(Machine machine, DiskReading disk) => FakeBackend(
  chats: ChatState.atRest,
  projects: Projects.all,
  machine: machine,
  disk: disk,
);

/// Starts the app at the phone drawing's size on the page's chats and
/// [machine], as the page's home draws it.
Future<void> showHomeWithMachine(WidgetTester tester, Machine machine) async {
  await showPhone(tester, pageBackend(machine));
  // The working avatar keeps moving; wait only for finite transitions.
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    "Given Search's chat drawing with the page's machine in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, MachinePage.drawn);

      final size = await captureWindow(tester, 'machine-bar.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's chat drawing with the page's machine in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, MachinePage.drawn);

      final size = await captureWindow(tester, 'machine-bar.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the Machine panel open over Search's chat drawing in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, MachinePage.drawn);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final size = await captureWindow(tester, 'machine-panel.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the Machine panel open over Search's chat drawing in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, MachinePage.drawn);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final size = await captureWindow(tester, 'machine-panel.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the Providers panel open from Claude's figure over Search's chat drawing in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, MachinePage.drawn);
      await openProvidersPanel(tester, claudeMark);

      final size = await captureWindow(tester, 'providers-panel.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the Providers panel open from Claude's figure over Search's chat drawing in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, MachinePage.drawn);
      await openProvidersPanel(tester, claudeMark);

      final size = await captureWindow(tester, 'providers-panel.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Providers halfway up its rise from Claude's figure over Search's chat drawing in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, MachinePage.drawn);
      await tester.tap(onBar(findGlyph(claudeMark)));
      await tester.pump();
      await tester.pump(Motion.full.long ~/ 2);

      final size = await captureWindow(tester, 'providers-rising.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Providers halfway up its rise from Claude's figure over Search's chat drawing in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, MachinePage.drawn);
      await tester.tap(onBar(findGlyph(claudeMark)));
      await tester.pump();
      await tester.pump(Motion.full.long ~/ 2);

      final size = await captureWindow(tester, 'providers-rising.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Providers open on design page 32's two subscriptions, Claude's row combined, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, SubscriptionsDrawn.machine);
      await openProvidersPanel(tester, claudeMark);

      final size = await captureWindow(tester, 'providers-combined.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Providers open on design page 32's two subscriptions, Claude's row combined, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, SubscriptionsDrawn.machine);
      await openProvidersPanel(tester, claudeMark);

      final size = await captureWindow(tester, 'providers-combined.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Providers open on design page 32's two subscriptions, Claude's row opened per subscription, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, SubscriptionsDrawn.machine);
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));

      final size = await captureWindow(tester, 'providers-two.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Providers open on design page 32's two subscriptions, Claude's row opened per subscription, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, SubscriptionsDrawn.machine);
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));

      final size = await captureWindow(tester, 'providers-two.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Add a Claude subscription with Second and its token typed in, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, ProvidersDrawn.machine);
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, addSubscriptionButton);
      await typeSubscription(
        tester,
        name: 'Second',
        token: 'sk-ant-oat01-capture',
      );

      final size = await captureWindow(tester, 'providers-add.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Add a Claude subscription with Second and its token typed in, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, ProvidersDrawn.machine);
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, addSubscriptionButton);
      await typeSubscription(
        tester,
        name: 'Second',
        token: 'sk-ant-oat01-capture',
      );

      final size = await captureWindow(tester, 'providers-add.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Home with the drawing's chats and the page's machine in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showHomeWithMachine(tester, MachinePage.drawn);

      final size = await captureWindow(tester, 'phone-machine-home.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Home with the drawing's chats and design page 32's two subscriptions, new chats on Second, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showHomeWithMachine(tester, SubscriptionsDrawn.machine);

      final size = await captureWindow(
        tester,
        'phone-subscriptions-home.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Home with the drawing's chats and the page's machine in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showHomeWithMachine(tester, MachinePage.drawn);

      final size = await captureWindow(tester, 'phone-machine-home.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets("Given the Machine panel's sheet over Home in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showHomeWithMachine(tester, MachinePage.drawn);
    await openMachineSheet(tester);

    final size = await captureWindow(tester, 'phone-machine-sheet.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given the Machine panel's sheet over Home in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showHomeWithMachine(tester, MachinePage.drawn);
    await openMachineSheet(tester);

    final size = await captureWindow(tester, 'phone-machine-sheet.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given This PC's Machine on CPU, as design page 24's #d-cpu draws it, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(MachineDrawn.pc, MachineDrawn.pcDisk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final size = await captureWindow(tester, 'machine-page24-cpu.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on Memory, as design page 24's #d-mem draws it, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(MachineDrawn.pc, MachineDrawn.pcDisk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      final size = await captureWindow(tester, 'machine-page24-mem.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on Memory, as design page 24's #d-mem draws it, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(
        tester,
        page24Backend(MachineDrawn.pc, MachineDrawn.pcDisk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      final size = await captureWindow(tester, 'machine-page24-mem.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on Memory in a window 1280 by 560, its rows scrolled down a notch under its tiles and bar, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(MachineDrawn.pc, MachineDrawn.pcDisk),
        window: const Size(1280, 560),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      await turnWheel(
        tester,
        tester.getCenter(inMachinePanel(find.text('AGENTS'))),
        100,
      );
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(
        tester,
        'machine-page24-mem-scrolled.light',
      );

      expect(size, const Size(1280, 560));
    },
  );

  testWidgets(
    "Given This PC's Machine on Memory in a window 1280 by 560, its rows scrolled down a notch under its tiles and bar, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(
        tester,
        page24Backend(MachineDrawn.pc, MachineDrawn.pcDisk),
        window: const Size(1280, 560),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      await turnWheel(
        tester,
        tester.getCenter(inMachinePanel(find.text('AGENTS'))),
        100,
      );
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(
        tester,
        'machine-page24-mem-scrolled.dark',
      );

      expect(size, const Size(1280, 560));
    },
  );

  testWidgets(
    "Given This PC's Machine on Disk, as design page 24's #d-disk draws it, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(MachineDrawn.pc, MachineDrawn.pcDisk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      final size = await captureWindow(tester, 'machine-page24-disk.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine on kestrel, its worktrees open, as design page 24's #d-proj draws it, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(MachineDrawn.pc, MachineDrawn.pcDisk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.disk));
      await tapInMachine(tester, find.text('kestrel'));
      await tapInMachine(tester, find.text('Worktrees'));

      final size = await captureWindow(tester, 'machine-page24-proj.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This Mac's Machine on Memory, as design page 24's #d-mac draws it, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(MachineDrawn.mac, MachineDrawn.macDisk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      final size = await captureWindow(tester, 'machine-page24-mac.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This Mac's Machine on Disk, as design page 24's #d-macdisk draws it, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(MachineDrawn.mac, MachineDrawn.macDisk),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.disk));

      final size = await captureWindow(tester, 'machine-page24-macdisk.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine sheet on Memory, as design page 24's #p-pmem draws it, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a phone drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(
        tester,
        page24Backend(MachineDrawn.pc, MachineDrawn.pcDisk),
      );
      await openMachineSheet(tester);
      await tapInMachine(tester, find.text('Memory'));

      final size = await captureWindow(tester, 'machine-page24-pmem.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine sheet on Memory, as design page 24's #p-pmem draws it, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of a phone drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhone(
        tester,
        page24Backend(MachineDrawn.pc, MachineDrawn.pcDisk),
      );
      await openMachineSheet(tester);
      await tapInMachine(tester, find.text('Memory'));

      final size = await captureWindow(tester, 'machine-page24-pmem.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given This PC's Machine sheet on Disk, as design page 24's #p-pdisk draws it, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a phone drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(
        tester,
        page24Backend(MachineDrawn.pc, MachineDrawn.pcDisk),
      );
      await openMachineSheet(tester);
      await tapInMachine(tester, find.text('Disk'));

      final size = await captureWindow(tester, 'machine-page24-pdisk.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given This PC's Providers, every agent in it from Shift+click on Claude, as design page 24's #d-prov draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(ProvidersDrawn.machine, MachineDrawn.pcDisk),
      );
      await shiftClickProviders(tester, claudeMark);

      final size = await captureWindow(tester, 'providers-page24.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Providers, every agent in it from Shift+click on Claude, as design page 24's #d-prov draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(
        tester,
        page24Backend(ProvidersDrawn.machine, MachineDrawn.pcDisk),
      );
      await shiftClickProviders(tester, claudeMark);

      final size = await captureWindow(tester, 'providers-page24.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Providers, every agent in it from Shift+click on Claude, with the pointer on Codex's week's pace mark, as design page 24's #d-pace draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(ProvidersDrawn.machine, MachineDrawn.pcDisk),
      );
      await shiftClickProviders(tester, claudeMark);
      await restOn(tester, paceMarkOn(tester, barBeside(tester, '68% left')));

      final size = await captureWindow(tester, 'providers-page24-pace.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Providers, every agent in it from Shift+click on Claude, with Reset now's confirm open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        page24Backend(ProvidersDrawn.machine, MachineDrawn.pcDisk),
      );
      await shiftClickProviders(tester, claudeMark);
      await tapInProviders(tester, inProvidersPanel(find.text('Reset now')));

      final size = await captureWindow(
        tester,
        'providers-page24-confirm.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given This PC's Providers sheet, as design page 24's #p-pprov draws it, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of a phone drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(
        tester,
        page24Backend(ProvidersDrawn.machine, MachineDrawn.pcDisk),
      );
      await openProvidersSheet(tester);

      final size = await captureWindow(tester, 'providers-page24-pprov.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given This PC's Providers sheet, as design page 24's #p-pprov draws it, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of a phone drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhone(
        tester,
        page24Backend(ProvidersDrawn.machine, MachineDrawn.pcDisk),
      );
      await openProvidersSheet(tester);

      final size = await captureWindow(tester, 'providers-page24-pprov.dark');

      expect(size, phoneDrawing);
    },
  );
}
