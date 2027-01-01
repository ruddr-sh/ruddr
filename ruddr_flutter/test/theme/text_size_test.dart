import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/theme/text_size.dart' show TextSizeCap;

import '../support/app.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/motion.dart';
import '../support/phone.dart';

// How the app's text follows its device's size (A496): the phone's up to
// 200 %, its boxes as tall as their words need; the desktop's as it is set,
// its boxes at the heights they're drawn at.

/// An iPhone's largest accessibility size.
const largestOnIPhone = 3.1;

/// How many times its size at 100 % the word [text] is drawn.
double timesOf(WidgetTester tester, String text) =>
    MediaQuery.textScalerOf(tester.element(find.text(text))).scale(1);

/// Starts the app on a phone, its text at [scale] of its size, and lets it
/// settle.
Future<void> startPhone(WidgetTester tester, {required double scale}) async {
  setWindowSize(tester, phoneDrawing);
  setTextScale(tester, scale);
  await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
  await settle(tester);
}

void main() {
  testWidgets("Given a phone whose text is set to an iPhone's largest, 310 %, "
      'when Home shows, '
      'then its words stand at 200 %.', (tester) async {
    await startPhone(tester, scale: largestOnIPhone);

    expect(timesOf(tester, 'Focus'), largestText);
  });

  testWidgets('Given a phone whose text is set to 130 %, '
      'when Home shows, '
      'then its words stand at 130 %.', (tester) async {
    await startPhone(tester, scale: largestBefore14);

    expect(timesOf(tester, 'Focus'), largestBefore14);
  });

  testWidgets("Given a desktop's words, the text set to 310 %, "
      'when they show, '
      'then they stand at 310 %.', (tester) async {
    setTextScale(tester, largestOnIPhone);

    await tester.pumpWidget(
      const MaterialApp(
        home: FormFactorScope(
          formFactor: FormFactor.desktop,
          child: TextSizeCap(child: Text('Focus')),
        ),
      ),
    );

    expect(timesOf(tester, 'Focus'), largestOnIPhone);
  });
}
