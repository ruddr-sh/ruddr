import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/go_to.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/semantics.dart';
import 'review_go_to_test.dart' show openInCode;

// What Go to couldn't look for says why under its heading, and a click looks
// again (L699; loading.md): never nothing, as where nothing is found.

void main() {
  readsSemantics();

  group(
    "Given a review's Go to open, its repository's symbols ModelPicker, and the server refusing to search them,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(path: ReviewPage.folder),
          view: ReviewPage.viewOf([ReviewPage.note]),
          symbols: const [ReviewPage.modelPickerSymbol],
        );
      });

      testWidgets('when you type ModelPicker, '
          'then it says why under Symbols.', (tester) async {
        final search = Completer<void>();
        backend.reviewSymbolsHeld = search.future;
        await openInCode(tester, backend);
        await pressCtrlK(tester);

        await tester.enterText(goToBox, 'ModelPicker');
        await tester.pump();
        search.completeError(
          const Refused('the language server stopped', passes: true),
        );
        await letPageSettle(tester);

        expect(
          (
            inGoTo(
              find.textContaining("Couldn't look for symbols"),
            ).evaluate().length,
            inGoTo(
              find.textContaining('the language server stopped'),
            ).evaluate().length,
          ),
          (1, 1),
        );
      });

      testWidgets(
        'when you type ModelPicker, and click what it says as the server searches again, '
        'then ModelPicker is found, and nothing is said of a failure.',
        (tester) async {
          final search = Completer<void>();
          backend.reviewSymbolsHeld = search.future;
          await openInCode(tester, backend);
          await pressCtrlK(tester);
          await tester.enterText(goToBox, 'ModelPicker');
          await tester.pump();
          search.completeError(
            const Refused('the language server stopped', passes: true),
          );
          await letPageSettle(tester);

          backend.reviewSymbolsHeld = null;
          await tester.tap(
            inGoTo(find.textContaining("Couldn't look for symbols")),
          );
          await letPageSettle(tester);

          expect(
            (
              goToShown(tester).any((row) => row.contains('[ModelPicker]')),
              inGoTo(
                find.textContaining("Couldn't look for symbols"),
              ).evaluate().length,
            ),
            (true, 0),
          );
        },
      );
    },
  );
}
