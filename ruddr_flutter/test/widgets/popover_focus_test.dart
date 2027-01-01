import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;

// A popover's focus goes with it, whatever is open in it as it goes (A411).

/// The focus nodes made and not let go of since it was called, by what each
/// is called, until the test ends.
Set<String?> Function() _focusNodesKept() {
  final kept = <FocusNode>{};
  void heard(ObjectEvent event) {
    final node = event.object;
    if (node is! FocusNode) return;
    event is ObjectDisposed ? kept.remove(node) : kept.add(node);
  }

  FlutterMemoryAllocations.instance.addListener(heard);
  addTearDown(() => FlutterMemoryAllocations.instance.removeListener(heard));
  return () => {for (final node in kept) node.debugLabel};
}

void main() {
  testWidgets(
    'Given a sheet open over a desktop window, a field in it with the keys, '
    'when the window closes, '
    'then every focus node the popover made is let go of, with no error.',
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final kept = _focusNodesKept();
      final asks = PopoverAsks();
      addTearDown(asks.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Popover(
            sheetWidth: 400,
            asks: asks,
            anchor: (context, toggle) => const SizedBox.shrink(),
            panel: (context, close) => const SheetPanel(
              width: 400,
              padding: EdgeInsets.all(16),
              child: Material(child: TextField(autofocus: true)),
            ),
          ),
        ),
      );
      asks.ask();
      await settle(tester);
      final open = kept();

      await tester.pumpWidget(const SizedBox.shrink());

      expect(open, contains('Popover'));
      expect(kept(), isNot(contains('Popover')));
      expect(tester.takeException(), isNull);
    },
  );
}
