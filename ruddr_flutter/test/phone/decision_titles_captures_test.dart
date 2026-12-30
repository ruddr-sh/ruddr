import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/system.dart';
import 'decision_titles_test.dart' show showDecisionsAt;

// Captures of kestrel's Decisions on a tablet held upright and an unfolded
// phone: P8 and P10 with no answer to show, and the view state's others, each
// with its own (L722).

/// The view state's decisions, P8 and P10 waiting on you beside them.
FakeBackend _backend() => DecisionsView.backend(
  decisions: [
    DecisionsPage.p8.copyWith(question: DecisionsPage.p8Question),
    DecisionsPage.p10.copyWith(question: DecisionsPage.p10Question),
    ...DecisionsView.kestrel,
  ],
);

void main() {
  testWidgets('Given two decisions with no answer to show among others, '
      'when their list is captured 800 wide, in the light theme, '
      'then the capture is 800 by 1280.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDecisionsAt(tester, _backend(), const Size(800, 1280));

    final size = await captureWindow(tester, 'decision-titles.800.light');

    expect(size, const Size(800, 1280));
  });

  testWidgets('Given two decisions with no answer to show among others, '
      'when their list is captured 841 wide, in the dark theme, '
      'then the capture is 841 by 673.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showDecisionsAt(tester, _backend(), const Size(841, 673));

    final size = await captureWindow(tester, 'decision-titles.841.dark');

    expect(size, const Size(841, 673));
  });
}
