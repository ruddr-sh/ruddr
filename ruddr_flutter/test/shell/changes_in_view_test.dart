import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';

import '../support/changes_fixtures.dart';
import '../support/motion.dart';
import 'whats_new_test.dart' show appName, sheet, startWith;

// Changes builds only what's in view (A194; changelog.md, *Changes builds
// only what's in view*): its timeline is the app's long list, which builds
// the lines in view and a little past them, however many builds it holds.

/// Changes' scroll in its sheet.
final changesScroll = find.descendant(
  of: sheet,
  matching: find.byType(Scrollable),
);

/// The sentences of the lines Changes builds, in view or not.
List<String> linesBuilt(WidgetTester tester) => [
  for (final line in tester.widgetList<ChangeLine>(
    find.descendant(
      of: sheet,
      matching: find.byType(ChangeLine),
      skipOffstage: false,
    ),
  ))
    line.change.text,
];

/// Whether each line Changes builds stands within its view, or within the
/// room past its edges a view builds ahead, Flutter's own, which Changes'
/// keeps.
bool builtWithinView(WidgetTester tester) {
  final view = tester.getRect(changesScroll);
  const ahead = RenderAbstractViewport.defaultCacheExtent;
  return tester
      .widgetList<ChangeLine>(
        find.descendant(
          of: sheet,
          matching: find.byType(ChangeLine),
          skipOffstage: false,
        ),
      )
      .every((line) {
        final rect = tester.getRect(find.byWidget(line, skipOffstage: false));
        return rect.bottom > view.top - ahead && rect.top < view.bottom + ahead;
      });
}

void main() {
  group(
    'Given the app started again on the last of 50 builds the device ran, each of which brought 10 changes,',
    () {
      testWidgets(
        'when the app\'s name is clicked, '
        "then Changes builds only the lines in its view and a little past it, the newest build's first.",
        (tester) async {
          await startWith(tester, LongChanges.again(builds: 50, each: 10));

          await tester.tap(appName);
          await settle(tester);

          expect(
            (
              newest: linesBuilt(tester).first,
              within: builtWithinView(tester),
              oldest: linesBuilt(tester).contains(LongChanges.text(0, 9)),
            ),
            (newest: LongChanges.text(49, 0), within: true, oldest: false),
          );
        },
      );

      testWidgets(
        "when the app's name is clicked and Changes scrolled to the first build's last change, "
        "then it builds the lines in its view there, the first build's last change in sight among them, and no longer the newest build's.",
        (tester) async {
          await startWith(tester, LongChanges.again(builds: 50, each: 10));

          await tester.tap(appName);
          await settle(tester);
          await tester.scrollUntilVisible(
            find.text(LongChanges.text(0, 9)),
            600,
            scrollable: changesScroll,
            maxScrolls: 100,
          );
          await settle(tester);

          expect(
            (
              last: tester
                  .getRect(changesScroll)
                  .overlaps(tester.getRect(find.text(LongChanges.text(0, 9)))),
              within: builtWithinView(tester),
              newest: linesBuilt(tester).contains(LongChanges.text(49, 0)),
            ),
            (last: true, within: true, newest: false),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the app starting after the Reopen that brought the last of 50 builds the device ran, each of which brought 10 changes, '
    'when All changes is clicked, '
    "then the sheet keeps its top and grows down into Changes, which builds only the lines in its view and a little past it, the newest build's first.",
    (tester) async {
      await startWith(tester, LongChanges.afterReopen(builds: 50, each: 10));
      final before = tester.getRect(sheet);

      await tester.tap(find.text('All changes'));
      await settle(tester);
      final after = tester.getRect(sheet);

      expect(
        (
          top: after.top,
          grown: after.height > before.height,
          newest: linesBuilt(tester).first,
          within: builtWithinView(tester),
          oldest: linesBuilt(tester).contains(LongChanges.text(0, 9)),
        ),
        (
          top: before.top,
          grown: true,
          newest: LongChanges.text(49, 0),
          within: true,
          oldest: false,
        ),
      );
    },
  );
}
