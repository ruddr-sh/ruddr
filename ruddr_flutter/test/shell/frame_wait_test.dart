import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

// A view's wait for its next frame on WebView2 (L195; A145): it ends as the
// frame lands, or once its time is up with none, and leaves nothing
// listening to the view's frames either way, as a view that never draws
// again would otherwise keep.

void main() {
  group("Given a view's frames, its wait for the next given 250 ms,", () {
    late StreamController<void> frames;

    setUp(() {
      frames = StreamController<void>.broadcast(sync: true);
    });

    tearDown(() => frames.close());

    testWidgets('when 250 ms pass with no frame, '
        'then the wait has ended and nothing listens to the frames.', (
      tester,
    ) async {
      var ended = false;
      unawaited(
        nextOf(
          frames.stream,
          within: const Duration(milliseconds: 250),
        ).then((_) => ended = true),
      );

      await tester.pump(const Duration(milliseconds: 250));
      final heard = (ended: ended, listening: frames.hasListener);

      expect(heard, (ended: true, listening: false));
    });

    testWidgets('when a frame lands after 100 ms, '
        'then the wait has ended and nothing listens to the frames.', (
      tester,
    ) async {
      var ended = false;
      unawaited(
        nextOf(
          frames.stream,
          within: const Duration(milliseconds: 250),
        ).then((_) => ended = true),
      );

      await tester.pump(const Duration(milliseconds: 100));
      frames.add(null);
      await tester.pump();
      final heard = (ended: ended, listening: frames.hasListener);

      expect(heard, (ended: true, listening: false));
    });
  });
}
