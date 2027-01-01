import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/stair_slider.dart';

// The effort's slider (picker.md, *Effort*; A140): a stop for each value it
// is given, a click picking the nearest.

void main() {
  testWidgets(
    'Given an effort slider given no values, as an agent that lists none, '
    'when its track is clicked, '
    'then it picks nothing.',
    (tester) async {
      final picked = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Center(
            child: SizedBox(
              width: 280,
              child: StairSlider(
                values: const [],
                chosen: null,
                label: 'Effort',
                onChosen: picked.add,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(StairSlider));
      await tester.pump();

      expect(picked, isEmpty);
    },
  );
}
