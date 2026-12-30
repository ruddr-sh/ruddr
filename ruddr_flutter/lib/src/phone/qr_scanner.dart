import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../widgets/stays_live.dart';

/// What Scan can show about the camera.
enum ScanCamera { waiting, ready, refused, missing, busy, failed }

const _cameraAccess = MethodChannel('ruddr/scan_camera');
const _cameraState = EventChannel('ruddr/scan_camera_state');

final _cameraStates = _cameraState.receiveBroadcastStream().map(
  (event) => ScanCamera.values.byName(event as String),
);

typedef ScanCameraBuilder = Widget Function(Widget preview, ScanCamera camera);

/// The phone's camera, reading QR codes (A315).
abstract interface class QrScanner {
  /// Builds Scan around the camera's preview and its current state. [onRead]
  /// receives the words of each QR as often as the camera reads it.
  Widget view({
    required ValueChanged<String> onRead,
    required ScanCameraBuilder builder,
  });
}

/// The phone's camera, through mobile_scanner.
final qrScannerProvider = Provider<QrScanner>((ref) => const CameraScanner());

/// Uses mobile_scanner for the permission prompt, preview and QR readings.
final class CameraScanner implements QrScanner {
  const CameraScanner();

  @override
  Widget view({
    required ValueChanged<String> onRead,
    required ScanCameraBuilder builder,
  }) => _CameraView(onRead: onRead, builder: builder);
}

class _CameraView extends HookWidget {
  const _CameraView({required this.onRead, required this.builder});

  final ValueChanged<String> onRead;
  final ScanCameraBuilder builder;

  @override
  Widget build(BuildContext context) {
    final controller = useMemoized(
      () => MobileScannerController(
        autoStart: false,
        formats: const [BarcodeFormat.qrCode],
      ),
    );
    useListenable(controller);
    final native = useStream(_cameraStates).data ?? ScanCamera.waiting;
    final access = useState<ScanCamera?>(null);
    final checking = useRef(false);

    Future<void> start({required bool requestPermission}) async {
      if (checking.value) return;
      checking.value = true;
      try {
        final status = await _cameraAccess.invokeMethod<String>('access');
        if (!context.mounted) return;
        access.value = switch (status) {
          'missing' => ScanCamera.missing,
          'denied' when !requestPermission => ScanCamera.refused,
          _ => null,
        };
        if (access.value != null) {
          await controller.stop();
          return;
        }
        await controller.start();
      } on MissingPluginException {
        // The camera channels exist on phones.
      } finally {
        checking.value = false;
      }
    }

    useEffect(() {
      final lifecycle = AppLifecycleListener(
        onResume: () => unawaited(start(requestPermission: false)),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) unawaited(start(requestPermission: true));
      });
      return () {
        lifecycle.dispose();
        unawaited(controller.dispose());
      };
    }, [controller]);

    final camera =
        access.value ??
        switch ((controller.value.error?.errorCode, native)) {
          (MobileScannerErrorCode.permissionDenied, _) => ScanCamera.refused,
          (MobileScannerErrorCode.unsupported, _) => ScanCamera.missing,
          (_, ScanCamera.busy) => ScanCamera.busy,
          (_?, _) => ScanCamera.failed,
          (null, ScanCamera.ready) when controller.value.isRunning =>
            ScanCamera.ready,
          _ => ScanCamera.waiting,
        };
    return builder(
      StaysLive(
        child: MobileScanner(
          controller: controller,
          useAppLifecycleState: false,
          onDetect: (capture) {
            for (final code in capture.barcodes) {
              if (code.rawValue case final words?) onRead(words);
            }
          },
          errorBuilder: (context, error) => const SizedBox.expand(),
        ),
      ),
      camera,
    );
  }
}
