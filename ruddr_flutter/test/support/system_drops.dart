import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/system_drops.dart';

// What another app drags over the window, as a test drags it (A541).

/// Another app's drags, which a test makes, in place of the system's.
class GivenDrops implements SystemDrops {
  final _drags = StreamController<SystemDrag>.broadcast(sync: true);

  @override
  Stream<SystemDrag> get drags => _drags.stream;

  Override get given => systemDropsProvider.overrideWithValue(this);

  /// Drags something over the middle of what [over] finds, and lets what
  /// that shows begin.
  Future<void> drag(WidgetTester tester, Finder over) =>
      _tell(tester, DragOver(_pixels(tester, tester.getCenter(over))));

  /// Takes it out of the window again.
  Future<void> leave(WidgetTester tester) => _tell(tester, const DragGone());

  /// Drags [what], files' paths or web addresses, over the middle of what
  /// [on] finds, drops it there, and lets it come in.
  Future<void> drop(WidgetTester tester, Finder on, List<String> what) =>
      dropAt(tester, tester.getCenter(on), what);

  /// Drags [what] to [at] in the window, drops it there, and lets it come in.
  Future<void> dropAt(WidgetTester tester, Offset at, List<String> what) async {
    await _tell(tester, DragOver(_pixels(tester, at)));
    await _tell(tester, Dropped(_pixels(tester, at), what));
    await tester.pump();
    await tester.pump();
  }

  Offset _pixels(WidgetTester tester, Offset at) =>
      at * tester.view.devicePixelRatio;

  Future<void> _tell(WidgetTester tester, SystemDrag drag) async {
    _drags.add(drag);
    await tester.pump();
  }
}
