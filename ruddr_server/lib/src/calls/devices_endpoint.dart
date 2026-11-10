import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The phones calls are pushed to (SPEC §12.3, §24). Errors are
/// [AgentException]s.
class DevicesEndpoint extends Endpoint {
  /// Registers a push target: [fcmToken], the phone app's FCM token, on
  /// [platform]. Registering a token again keeps one row for it.
  Future<void> register(
    Session session,
    DevicePlatform platform,
    String fcmToken,
  ) => RuddrServices.devices.register(platform, fcmToken);
}
