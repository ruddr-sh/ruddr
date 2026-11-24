import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/webview.dart';

// A site's view on WebView2, a page by its address that isn't one of
// ours: none of the app's script in it but the head's keys (L105), and a
// touchpad's pans sent to it one at a time, each gesture's scroller kept
// from its first pan (L106).

/// The page's answer to a pan: where the scroller it moved is, down the
/// page, as [sitePan] tells it.
String toldScroller(List<int> place) => '{"value":{"y":$place},"error":null}';

void main() {
  testWidgets("Given a site's view, "
      'when it is made, '
      "then it carries none of the app's script but the head's keys.", (
    tester,
  ) async {
    final channels = WebViewChannels(wheelLines: 3)..answer(tester);

    await showPageView(tester, size: const Size(600, 400), zoom: 1, site: true);

    expect(
      [
        for (final script
            in channels.made.single['initialUserScripts']! as List)
          (script as Map)['source'],
      ],
      [siteKeys],
    );
  });

  testWidgets("Given a site's view with a touchpad's first pan of 10 points "
      'still in its page, '
      'when the fingers move 15 and then 20 points more up, '
      'then the page takes the two as one pan of 35 points down once the '
      'first returns.', (tester) async {
    final first = Completer<String?>();
    var answered = 0;
    final channels = WebViewChannels(
      wheelLines: 3,
      page: (call) =>
          answered++ == 0 ? first.future : Future.value(toldScroller([])),
    )..answer(tester);
    final middle = await showPageView(
      tester,
      size: const Size(600, 400),
      zoom: 1,
      site: true,
    );
    final pad = TestPointer(2, PointerDeviceKind.trackpad);
    await tester.sendEventToBinding(pad.panZoomStart(middle));
    await tester.sendEventToBinding(
      pad.panZoomUpdate(middle, pan: const Offset(0, -10)),
    );
    await tester.pump();

    await tester.sendEventToBinding(
      pad.panZoomUpdate(middle, pan: const Offset(0, -25)),
    );
    await tester.sendEventToBinding(
      pad.panZoomUpdate(middle, pan: const Offset(0, -45)),
    );
    await tester.pump();
    first.complete(toldScroller([1, 0, 2]));
    await tester.pump();
    await tester.pump();

    expect(
      [for (final run in channels.pageRunsOf(sitePan)) run['dy']],
      [10, 35],
    );
  });

  testWidgets("Given a site's view whose page told where the scroller of a "
      "gesture's first pan is, "
      'when the fingers move on, '
      'then the next pan asks the page for that scroller.', (tester) async {
    final channels = WebViewChannels(
      wheelLines: 3,
      page: (call) async => toldScroller([1, 0, 2]),
    )..answer(tester);
    final middle = await showPageView(
      tester,
      size: const Size(600, 400),
      zoom: 1,
      site: true,
    );
    final pad = TestPointer(2, PointerDeviceKind.trackpad);
    await tester.sendEventToBinding(pad.panZoomStart(middle));
    await tester.sendEventToBinding(
      pad.panZoomUpdate(middle, pan: const Offset(0, -10)),
    );
    await tester.pump();

    await tester.sendEventToBinding(
      pad.panZoomUpdate(middle, pan: const Offset(0, -20)),
    );
    await tester.pump();

    expect(channels.pageRunsOf(sitePan).last['latched'], {
      'y': [1, 0, 2],
    });
  });

  testWidgets("Given a site's view whose page told where a gesture's "
      'scroller is, '
      'when the fingers lift and move again, '
      "then the new gesture's first pan asks the page to find its own.", (
    tester,
  ) async {
    final channels = WebViewChannels(
      wheelLines: 3,
      page: (call) async => toldScroller([1, 0, 2]),
    )..answer(tester);
    final middle = await showPageView(
      tester,
      size: const Size(600, 400),
      zoom: 1,
      site: true,
    );
    final pad = TestPointer(2, PointerDeviceKind.trackpad);
    await tester.sendEventToBinding(pad.panZoomStart(middle));
    await tester.sendEventToBinding(
      pad.panZoomUpdate(middle, pan: const Offset(0, -10)),
    );
    await tester.pump();

    await tester.sendEventToBinding(pad.panZoomEnd());
    await tester.sendEventToBinding(pad.panZoomStart(middle));
    await tester.sendEventToBinding(
      pad.panZoomUpdate(middle, pan: const Offset(0, -10)),
    );
    await tester.pump();

    expect(channels.pageRunsOf(sitePan).last['latched'], isEmpty);
  });

  testWidgets(
    "Given a site's view whose page still reads where a gesture's first pan moved its scroller across, "
    'when the fingers lift and move again, and the page then tells it, '
    "then the new gesture's first pan asks the page to find its own.",
    (tester) async {
      final first = Completer<String?>();
      var answered = 0;
      final channels = WebViewChannels(
        wheelLines: 3,
        page: (call) =>
            answered++ == 0 ? first.future : Future.value(toldScroller([])),
      )..answer(tester);
      final middle = await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1,
        site: true,
      );
      final pad = TestPointer(2, PointerDeviceKind.trackpad);
      await tester.sendEventToBinding(pad.panZoomStart(middle));
      await tester.sendEventToBinding(
        pad.panZoomUpdate(middle, pan: const Offset(-10, 0)),
      );
      await tester.pump();

      await tester.sendEventToBinding(pad.panZoomEnd());
      await tester.sendEventToBinding(pad.panZoomStart(middle));
      await tester.sendEventToBinding(
        pad.panZoomUpdate(middle, pan: const Offset(0, -10)),
      );
      await tester.pump();
      first.complete('{"value":{"x":[1,0,2]},"error":null}');
      await tester.pump();
      await tester.pump();

      expect(channels.pageRunsOf(sitePan).last['latched'], isEmpty);
    },
  );
}
