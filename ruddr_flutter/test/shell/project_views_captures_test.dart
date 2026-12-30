import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/rail.dart' show Rail;

import '../support/app.dart' show mouseIn;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';
import '../support/project_terminals.dart' show projectViewNamed, waitOutMotion;
import '../support/project_views.dart';
import '../support/pull_requests.dart' show startOnHarborPhone;
import '../support/system.dart' show setSystemBrightness;

// Captures of a project's views as icons in one row (page 106's
// `#rail-icons`; L737), in the rail as drawn and at its narrowest, and on the
// phone.

void main() {
  testWidgets(
    'Given harbor, on GitHub, two of its decisions, a piece of its work and a terminal waiting on you, in the light theme, '
    'when the mouse rests on PRs in the rail as wide as drawn, '
    'then the capture is as wide as the rail.',
    (tester) async {
      await startOnViews(
        tester,
        harborWaiting(decisions: 2, work: true, printed: true),
        project: MadeUp.harbor.id,
        theme: Brightness.light,
      );
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(projectViewNamed('PRs')));
      await waitOutMotion(tester);
      final size = await captureElement(
        tester,
        find.byType(Rail),
        'project-views.light',
      );

      expect(size.width, tester.getRect(find.byType(Rail)).width.ceil());
    },
  );

  testWidgets(
    'Given harbor, on GitHub, two of its decisions, a piece of its work and a terminal waiting on you, in the light theme, '
    'when the mouse rests on Pages in the rail as narrow as a drag leaves it, '
    'then the capture is as wide as the rail.',
    (tester) async {
      await startOnViews(
        tester,
        harborWaiting(decisions: 2, work: true, printed: true),
        project: MadeUp.harbor.id,
        widths: narrowRail,
        theme: Brightness.light,
      );
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(projectViewNamed('Pages')));
      await waitOutMotion(tester);
      final size = await captureElement(
        tester,
        find.byType(Rail),
        'project-views-narrow.light',
      );

      expect(size.width, tester.getRect(find.byType(Rail)).width.ceil());
    },
  );

  testWidgets(
    'Given harbor, on GitHub, two of its decisions, a piece of its work and a terminal waiting on you, in the dark theme, '
    'when the mouse rests on PRs in the rail as wide as drawn, '
    'then the capture is as wide as the rail.',
    (tester) async {
      await startOnViews(
        tester,
        harborWaiting(decisions: 2, work: true, printed: true),
        project: MadeUp.harbor.id,
        theme: Brightness.dark,
      );
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(projectViewNamed('PRs')));
      await waitOutMotion(tester);
      final size = await captureElement(
        tester,
        find.byType(Rail),
        'project-views.dark',
      );

      expect(size.width, tester.getRect(find.byType(Rail)).width.ceil());
    },
  );

  testWidgets(
    'Given harbor, on GitHub, two of its decisions, a piece of its work and a terminal waiting on you, in the dark theme, '
    'when the mouse rests on Pages in the rail as narrow as a drag leaves it, '
    'then the capture is as wide as the rail.',
    (tester) async {
      await startOnViews(
        tester,
        harborWaiting(decisions: 2, work: true, printed: true),
        project: MadeUp.harbor.id,
        widths: narrowRail,
        theme: Brightness.dark,
      );
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(projectViewNamed('Pages')));
      await waitOutMotion(tester);
      final size = await captureElement(
        tester,
        find.byType(Rail),
        'project-views-narrow.dark',
      );

      expect(size.width, tester.getRect(find.byType(Rail)).width.ceil());
    },
  );

  testWidgets(
    'Given harbor, on GitHub, twelve of its decisions waiting on you, in the dark theme, '
    'when the mouse rests on Pages in the rail as wide as drawn, '
    'then the capture is as wide as the rail.',
    (tester) async {
      await startOnViews(
        tester,
        harborWaiting(decisions: 12),
        project: MadeUp.harbor.id,
        theme: Brightness.dark,
      );
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(projectViewNamed('Pages')));
      await waitOutMotion(tester);
      final size = await captureElement(
        tester,
        find.byType(Rail),
        'project-views-twelve.dark',
      );

      expect(size.width, tester.getRect(find.byType(Rail)).width.ceil());
    },
  );

  testWidgets('Given atlas, in no repository on GitHub, in the light theme, '
      'when the mouse rests on Notes in the rail as wide as drawn, '
      'then the capture is as wide as the rail.', (tester) async {
    await startOnViews(
      tester,
      harborWaiting(decisions: 0),
      project: MadeUp.atlas.id,
      theme: Brightness.light,
    );
    final mouse = await mouseIn(tester);

    await mouse.moveTo(tester.getCenter(projectViewNamed('Notes')));
    await waitOutMotion(tester);
    final size = await captureElement(
      tester,
      find.byType(Rail),
      'project-views-six.light',
    );

    expect(size.width, tester.getRect(find.byType(Rail)).width.ceil());
  });

  testWidgets('Given atlas, in no repository on GitHub, in the light theme, '
      'when the mouse rests on Notes in the rail as narrow as a drag leaves it, '
      'then the capture is as wide as the rail.', (tester) async {
    await startOnViews(
      tester,
      harborWaiting(decisions: 0),
      project: MadeUp.atlas.id,
      widths: narrowRail,
      theme: Brightness.light,
    );
    final mouse = await mouseIn(tester);

    await mouse.moveTo(tester.getCenter(projectViewNamed('Notes')));
    await waitOutMotion(tester);
    final size = await captureElement(
      tester,
      find.byType(Rail),
      'project-views-six-narrow.light',
    );

    expect(size.width, tester.getRect(find.byType(Rail)).width.ceil());
  });

  testWidgets(
    'Given harbor on the phone, on GitHub, two of its decisions, a piece of its work and a terminal waiting on you, in the light theme, '
    'when its views show on Home, '
    'then the capture is the size of that screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(
        tester,
        harborWaiting(decisions: 2, work: true, printed: true),
        page: null,
        size: phoneDrawing,
      );

      final size = await captureWindow(tester, 'phone-project-views.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given harbor on the phone, on GitHub, two of its decisions, a piece of its work and a terminal waiting on you, in the dark theme, '
    'when its views show on Home, '
    'then the capture is the size of that screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(
        tester,
        harborWaiting(decisions: 2, work: true, printed: true),
        page: null,
        size: phoneDrawing,
      );

      final size = await captureWindow(tester, 'phone-project-views.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given harbor on the narrowest phone, on GitHub, two of its decisions, a piece of its work and a terminal waiting on you, in the light theme, '
    'when its views show on Home, '
    'then the capture is the size of that screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(
        tester,
        harborWaiting(decisions: 2, work: true, printed: true),
        page: null,
        size: narrowPhone,
      );

      final size = await captureWindow(
        tester,
        'phone-project-views-narrow.light',
      );

      expect(size, narrowPhone);
    },
  );

  testWidgets(
    'Given harbor on the narrowest phone, its text at its largest, on GitHub, two of its decisions, a piece of its work and a terminal waiting on you, in the light theme, '
    'when its views show on Home, '
    'then the capture is the size of that screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setTextScaleOfPhone(largestText);
      await startOnHarborPhone(
        tester,
        harborWaiting(decisions: 2, work: true, printed: true),
        page: null,
        size: narrowPhone,
      );

      final size = await captureWindow(
        tester,
        'phone-project-views-large.light',
      );

      expect(size, narrowPhone);
    },
  );
}
