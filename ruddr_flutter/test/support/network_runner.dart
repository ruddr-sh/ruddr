import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/phone_moves.dart';

/// The runner's side of its channel: what it tells, and whether the app
/// listens to it.
final class Runner extends MockStreamHandler {
  Runner._({required this.hasNetwork});

  /// One that stands behind [messenger]'s channel until the test ends, the
  /// phone with a network as the app starts listening, unless it
  /// [hasNetwork] none, which it tells then, as Android's and iOS's do.
  factory Runner.stand(
    TestDefaultBinaryMessenger messenger, {
    bool hasNetwork = true,
  }) {
    final runner = Runner._(hasNetwork: hasNetwork);
    messenger.setMockStreamHandler(networkChannel, runner);
    addTearDown(() => messenger.setMockStreamHandler(networkChannel, null));
    return runner;
  }

  final bool hasNetwork;

  MockStreamHandlerEventSink? _tells;

  bool get heard => _tells != null;

  void networkChanges() => _tells!.success(null);

  void networkGoes() => _tells!.success(networkGone);

  @override
  void onListen(Object? arguments, MockStreamHandlerEventSink events) {
    _tells = events;
    if (!hasNetwork) networkGoes();
  }

  @override
  void onCancel(Object? arguments) => _tells = null;
}
