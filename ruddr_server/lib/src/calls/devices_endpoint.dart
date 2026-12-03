import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../pairing/pairing.dart';
import '../services.dart';

/// The phones calls are pushed to (SPEC §12.3, §24). Errors are
/// [AgentException]s.
class DevicesEndpoint extends Endpoint {
  /// Registers a push target: [fcmToken], the phone app's FCM token, on
  /// [platform]. Registering a token again keeps one row for it. Yours
  /// alone (S269): a phone's pairing code is pushed to its target, so only
  /// a paired app's call registers one.
  Future<void> register(
    Session session,
    DevicePlatform platform,
    String fcmToken,
  ) => RuddrServices.ownerVoice.speak(
    session,
    () => RuddrServices.devices.register(
      platform,
      fcmToken,
      pairedDeviceId: Pairing.appOf(session),
    ),
  );
}
