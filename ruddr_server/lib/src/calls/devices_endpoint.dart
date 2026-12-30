import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../pairing/pairing.dart';
import '../services.dart';
import '../timing/frame_times.dart';

/// The phones calls are pushed to (SPEC §12.3, §24), and what each paired
/// device counts of its frames (S965). Errors are [AgentException]s.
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

  /// Takes what this device counted of its frames as you scrolled, a few
  /// [stretches] of it, its app of Ruddr's [version] (S965; [FrameTimes]).
  /// Kept after its reply, so it waits for none of it, and none that can't be
  /// kept fails it. Yours alone: only a paired app's call tells any.
  Future<void> scrolled(
    Session session,
    List<ScrollStretch> stretches, {
    String? version,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    if (Pairing.appOf(session) case final app?) {
      RuddrServices.frameTimes.keep(app, stretches, version: version);
    }
  });
}
