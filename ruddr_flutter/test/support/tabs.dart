import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

// A panel's choice of a few views, the rail's tabs (look.md, *Tabs*;
// buttons/p3 A; A222).

/// How a tab stands: how tall, its words' type, and whether a track holds
/// it, on the well's ground.
typedef TabLook = ({double tall, double type, bool tracked});

/// The [Tabs] that hold [tab], a tab's words.
Finder tabsOf(Finder tab) =>
    find.ancestor(of: tab, matching: find.byWidgetPredicate((w) => w is Tabs));

/// Where the tab whose words [tab] finds stands: its ground's box, raised
/// or not.
Rect tabRectOf(WidgetTester tester, Finder tab) => tester.getRect(
  find.ancestor(of: tab, matching: find.byType(Container)).first,
);

/// How the tab whose words [tab] finds stands ([TabLook]).
TabLook tabLookOf(WidgetTester tester, Finder tab) {
  final tabs = tabsOf(tab).first;
  final track =
      tester
              .widget<Container>(
                find
                    .descendant(of: tabs, matching: find.byType(Container))
                    .first,
              )
              .decoration
          as BoxDecoration?;
  return (
    tall: tester
        .getSize(find.ancestor(of: tab, matching: find.byType(Container)).first)
        .height,
    type: tester
        .widget<RichText>(
          find.descendant(of: tab, matching: find.byType(RichText)).first,
        )
        .text
        .style!
        .fontSize!,
    tracked: track?.color == Palette.of(tester.element(tabs)).well,
  );
}

/// How the rail's tabs stand on the device [tab] is drawn on, as its All
/// and Focus do ([LensTabs]): as tall as [Tabs.heightOn] says, their words
/// in the s type, or the m type at the phone's thumb's height, in a track.
TabLook railTabLookOn(WidgetTester tester, Finder tab) {
  final context = tester.element(tab);
  return (
    tall: Tabs.heightOn(context),
    type: FormFactor.of(context) == FormFactor.phone
        ? FontSizes.m
        : FontSizes.s,
    tracked: true,
  );
}
