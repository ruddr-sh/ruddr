import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/count_pill.dart';

/// A count of [count] in [fontSize], 18 high with 5 on each side, offered
/// [room] across at its row's end, as a row of Needs you offers its ring
/// the width of the time above it.
Widget offered(double room, {required int count, required double fontSize}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: room,
          child: Align(
            alignment: Alignment.centerRight,
            child: CountPill(
              count,
              across: 18,
              side: 5,
              decoration: const BoxDecoration(),
              style: TextStyle(fontSize: fontSize, height: 1),
            ),
          ),
        ),
      ),
    );

/// How wide the count's number is.
double numberWidth(WidgetTester tester) =>
    tester.getSize(find.byType(Text)).width;

void main() {
  testWidgets('Given a count of 12 in 11-point figures, '
      'when it is offered 200 across, '
      'then it is its number with 5 on each side.', (tester) async {
    await tester.pumpWidget(offered(200, count: 12, fontSize: 11));

    expect(
      tester.getSize(find.byType(CountPill)).width,
      numberWidth(tester) + 2 * 5,
    );
  });

  testWidgets('Given a count of 12 in 11-point figures, '
      'when it is offered 200 across, '
      'then its number stands in its middle.', (tester) async {
    await tester.pumpWidget(offered(200, count: 12, fontSize: 11));

    expect(
      tester.getCenter(find.byType(Text)),
      tester.getCenter(find.byType(CountPill)),
    );
  });

  testWidgets('Given a count of 1 in 4-point figures, '
      'when it is offered 200 across, '
      'then it is 18 across, its least.', (tester) async {
    await tester.pumpWidget(offered(200, count: 1, fontSize: 4));

    expect(tester.getSize(find.byType(CountPill)), const Size(18, 18));
  });

  testWidgets('Given a count of 1 in 4-point figures, '
      'when it is offered 200 across, '
      'then its number stands in its middle.', (tester) async {
    await tester.pumpWidget(offered(200, count: 1, fontSize: 4));

    expect(
      tester.getCenter(find.byType(Text)),
      tester.getCenter(find.byType(CountPill)),
    );
  });
}
