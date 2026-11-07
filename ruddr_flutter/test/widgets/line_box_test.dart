import 'package:command_flutter/src/theme/tokens.dart';
import 'package:command_flutter/src/widgets/line_box.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const contentKey = ValueKey('line content');

/// Gives a line room wider than its short child, as a thread does.
Widget frame(TextDirection direction, LineBox line) => Directionality(
  textDirection: direction,
  child: Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 240),
      child: line,
    ),
  ),
);

void main() {
  testWidgets('Given a left-to-right line wider and taller than its content, '
      'when no alignment is specified, '
      'then the content stays at the start and centred vertically.', (
    tester,
  ) async {
    const line = LineBox(
      fontSize: FontSizes.s,
      child: SizedBox(key: contentKey, width: 32, height: 8),
    );

    await tester.pumpWidget(frame(TextDirection.ltr, line));
    final box = tester.getRect(find.byType(LineBox));
    final content = tester.getRect(find.byKey(contentKey));

    expect(content.width, lessThan(box.width));
    expect(content.height, lessThan(box.height));
    expect(content.left, box.left);
    expect(content.center.dy, box.center.dy);
  });

  testWidgets('Given a right-to-left line wider and taller than its content, '
      'when no alignment is specified, '
      'then the content stays at the start and centred vertically.', (
    tester,
  ) async {
    const line = LineBox(
      fontSize: FontSizes.s,
      child: SizedBox(key: contentKey, width: 32, height: 8),
    );

    await tester.pumpWidget(frame(TextDirection.rtl, line));
    final box = tester.getRect(find.byType(LineBox));
    final content = tester.getRect(find.byKey(contentKey));

    expect(content.width, lessThan(box.width));
    expect(content.height, lessThan(box.height));
    expect(content.right, box.right);
    expect(content.center.dy, box.center.dy);
  });

  testWidgets(
    'Given a left-to-right line wider and taller than its content, '
    'when end alignment is specified, '
    'then the content ends at the line edge and remains centred vertically.',
    (tester) async {
      const line = LineBox(
        fontSize: FontSizes.s,
        alignment: AlignmentDirectional.centerEnd,
        child: SizedBox(key: contentKey, width: 32, height: 8),
      );

      await tester.pumpWidget(frame(TextDirection.ltr, line));
      final box = tester.getRect(find.byType(LineBox));
      final content = tester.getRect(find.byKey(contentKey));

      expect(content.width, lessThan(box.width));
      expect(content.height, lessThan(box.height));
      expect(content.right, box.right);
      expect(content.center.dy, box.center.dy);
    },
  );

  testWidgets('Given an end-aligned line in a left-to-right context, '
      'when the inherited direction changes to right-to-left, '
      'then the content follows the new end and stays centred vertically.', (
    tester,
  ) async {
    const line = LineBox(
      fontSize: FontSizes.s,
      alignment: AlignmentDirectional.centerEnd,
      child: SizedBox(key: contentKey, width: 32, height: 8),
    );
    await tester.pumpWidget(frame(TextDirection.ltr, line));
    final before = tester.getRect(find.byKey(contentKey));

    await tester.pumpWidget(frame(TextDirection.rtl, line));
    final box = tester.getRect(find.byType(LineBox));
    final after = tester.getRect(find.byKey(contentKey));

    expect(after.left, box.left);
    expect(after.left, lessThan(before.left));
    expect(after.center.dy, box.center.dy);
  });
}
