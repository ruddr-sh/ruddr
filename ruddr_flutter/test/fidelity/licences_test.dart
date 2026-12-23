import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';

import '../support/captures.dart';
import '../support/licence_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/release_fixtures.dart';
import 'whats_new_test.dart' show startOnDesktop, startOnPhone;

// Design page 107's Licences, beside its drawings (A412): `new-lic` on the
// desktop, `phone-lic` on the phone, Geist's text open in each.

/// Page 107's releases, as a device that ran the first two starts on 1.1.0.
Future<KnownChanges> _updated(TargetPlatform platform) => startedAs(
  'b110',
  carries: [...PageReleases.v110, ...PageReleases.v101, ...PageReleases.v100],
  ran: {
    'b101': [...PageReleases.v101, ...PageReleases.v100],
  },
  platform: platform,
);

/// Opens Licences from Changes, and Geist's text in it.
Future<void> _openGeist(WidgetTester tester) async {
  for (final words in ['All changes', 'Licences', 'Geist']) {
    await tester.tap(inSheet(words));
    await settle(tester);
  }
}

void main() {
  setUp(() => registryHolds(pageLicences));

  group("Given a desktop updated to 1.1.0, What's new showing,", () {
    late KnownChanges changes;

    setUp(() async => changes = await _updated(TargetPlatform.windows));

    testWidgets("when Geist's text is open in Licences in the light theme, "
        'then its capture is the size of a desktop drawing.', (tester) async {
      await startOnDesktop(tester, Brightness.light, changes);
      await _openGeist(tester);

      final size = await captureWindow(tester, 'licences.light');

      expect(size, desktopDrawing);
    });

    testWidgets("when Geist's text is open in Licences in the dark theme, "
        'then its capture is the size of a desktop drawing.', (tester) async {
      await startOnDesktop(tester, Brightness.dark, changes);
      await _openGeist(tester);

      final size = await captureWindow(tester, 'licences.dark');

      expect(size, desktopDrawing);
    });
  });

  group("Given a phone updated to 1.1.0, What's new showing,", () {
    late KnownChanges changes;

    setUp(() async => changes = await _updated(TargetPlatform.android));

    testWidgets("when Geist's text is open in Licences in the light theme, "
        'then its capture is the size of a phone drawing.', (tester) async {
      await startOnPhone(tester, Brightness.light, changes);
      await _openGeist(tester);

      final size = await captureWindow(tester, 'licences.phone.light');

      expect(size, phoneDrawing);
    });

    testWidgets("when Geist's text is open in Licences in the dark theme, "
        'then its capture is the size of a phone drawing.', (tester) async {
      await startOnPhone(tester, Brightness.dark, changes);
      await _openGeist(tester);

      final size = await captureWindow(tester, 'licences.phone.dark');

      expect(size, phoneDrawing);
    });
  });
}
