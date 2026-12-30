import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/scroll_stretch.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

// What the frames of your scrolls took, on the wire (A746; S965).

void main() {
  test(
    "Given a scroll of the phone's chat under a sheet, its longest build 8.9 ms, "
    'when the app tells the server of it, '
    'then the server gets it whole, its times to a part of a millisecond, and the version that tells it.',
    () async {
      final api = FakeApi();

      await backendOver(api).tellScrolled(const [
        ScrollStretch(
          view: ScrolledView.chat,
          sheet: SheetOver.over,
          refreshRate: 120,
          frames: 48,
          late: 3,
          longestBuild: Duration(microseconds: 8900),
          longestRaster: Duration(microseconds: 4200),
          longestFrame: Duration(microseconds: 21500),
          took: Duration(milliseconds: 640),
        ),
      ], version: '1.1.0-50');

      final (:stretches, :version) = api.scrolled.single;
      final told = stretches.single;
      expect(version, '1.1.0-50');
      expect(
        (
          view: told.view,
          sheet: told.sheet,
          rate: told.refreshRate,
          frames: told.frames,
          late: told.late,
          build: told.longestBuildMs,
          raster: told.longestRasterMs,
          frame: told.longestFrameMs,
          took: told.took,
        ),
        (
          view: wire.ScrolledView.chat,
          sheet: wire.SheetOver.over,
          rate: 120.0,
          frames: 48,
          late: 3,
          build: 8.9,
          raster: 4.2,
          frame: 21.5,
          took: const Duration(milliseconds: 640),
        ),
      );
    },
  );

  test('Given a swipe back that ten frames drew, two of them late, '
      'when the app tells the server of it, '
      'then the server gets it by its own name (A789).', () async {
    final api = FakeApi();

    await backendOver(api).tellScrolled(const [
      ScrollStretch(
        view: ScrolledView.swipeBack,
        refreshRate: 120,
        frames: 10,
        late: 2,
        took: Duration(milliseconds: 300),
      ),
    ]);

    final told = api.scrolled.single.stretches.single;
    expect(
      (view: told.view, frames: told.frames, late: told.late),
      (view: wire.ScrolledView.swipeBack, frames: 10, late: 2),
    );
  });

  test("Given a scroll of a page's, whose web view tells no build, "
      'when the app tells the server of it, '
      'then the server gets none for it.', () async {
    final api = FakeApi();

    await backendOver(api).tellScrolled(const [
      ScrollStretch(
        view: ScrolledView.page,
        refreshRate: 60,
        frames: 5,
        late: 1,
        longestFrame: Duration(milliseconds: 50),
        took: Duration(milliseconds: 101),
      ),
    ]);

    final told = api.scrolled.single.stretches.single;
    expect(
      (
        view: told.view,
        sheet: told.sheet,
        build: told.longestBuildMs,
        raster: told.longestRasterMs,
        frame: told.longestFrameMs,
      ),
      (
        view: wire.ScrolledView.page,
        sheet: null,
        build: null,
        raster: null,
        frame: 50.0,
      ),
    );
  });
}
