import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/pull_requests.dart';
import '../support/system.dart';

// A project's PRs view captured (A381; design page 98, its lane in
// today's window), harbor's Collaborators in page 98's shapes, at the
// page's 1280 × 800, light and dark, for the coordinator to draw its As
// built from.

void main() {
  testWidgets("Given harbor's PRs in page 98's shapes and the light theme, "
      'when its Collaborators shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));

    final size = await captureWindow(tester, 'project-prs-collaborators');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's PRs in page 98's shapes and the dark theme, "
      'when its Collaborators shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));

    final size = await captureWindow(tester, 'project-prs-collaborators.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's PRs in page 98's shapes and the light theme, "
      "when you rest on #5690's badge of #3410 and the window is captured, "
      'then the capture is the size of a desktop drawing (github-prs/p2 B).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));
    await restOnBadge(tester, 3410);

    final size = await captureWindow(tester, 'project-prs-issue-card');

    expect(size, desktopDrawing);
  });

  testWidgets("Given harbor's PRs in page 98's shapes and the dark theme, "
      "when you rest on #5690's badge of #3410 and the window is captured, "
      'then the capture is the size of a desktop drawing (github-prs/p2 B).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));
    await restOnBadge(tester, 3410);

    final size = await captureWindow(tester, 'project-prs-issue-card.dark');

    expect(size, desktopDrawing);
  });
}
