import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart';

// The line a list draws against a bar while its rows go on under it
// (polish.md, *13*; L251).

/// The lines the scrolls in [within] draw against their bars.
Finder barLinesIn(Finder within) =>
    find.descendant(of: within, matching: find.byType(BarLine));

/// How far [line] shows, from 0, gone, to 1, drawn whole.
double lineShown(WidgetTester tester, Finder line) => tester
    .widget<FadeTransition>(
      find.descendant(of: line, matching: find.byType(FadeTransition)),
    )
    .opacity
    .value;
