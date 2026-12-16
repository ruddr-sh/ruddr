import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../pairing/pairing.dart';
import '../services.dart';

/// The phones calls are pushed to (SPEC §12.3, §24). Errors are
/// [AgentException]s.
class DevicesEndpoint extends Endpoint {
  /// Registers a push target: [fcmToken], the phone app's FCM token, on
  /// [platform], with the public half of its phone's [noteKey] (S449),
  /// which each push is sealed to and an older app sends none of.
  /// Registering a token again keeps one row for it, as this call says.
  /// Yours alone (S269): only a paired app's call registers one.
  Future<void> register(
    Session session,
    DevicePlatform platform,
    String fcmToken, {
    String? noteKey,
  }) => RuddrServices.ownerVoice.speak(
    session,
    () => RuddrServices.devices.register(
      platform,
      fcmToken,
      pairedDeviceId: Pairing.appOf(session),
      noteKey: noteKey,
    ),
  );
}
