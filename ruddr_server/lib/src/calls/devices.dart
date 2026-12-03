import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';

/// The phones a call is pushed to (SPEC §11, §24; S51), one `device` row per
/// FCM token, kept until FCM says the token is unregistered.
final class Devices {
  Devices({required this.withSession});

  final WithSession withSession;

  /// Registers [fcmToken], a [platform] app's, as the paired app
  /// [pairedDeviceId] registers it (S269): one row per token, its platform,
  /// time and paired app the latest registration's.
  ///
  /// Throws [AgentException] `invalid` for an empty token.
  Future<void> register(
    DevicePlatform platform,
    String fcmToken, {
    int? pairedDeviceId,
  }) async {
    final token = fcmToken.trim();
    if (token.isEmpty) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'name the device\'s FCM token',
      );
    }
    final now = DateTime.now().toUtc();
    Future<bool> update() => withSession((session) async {
      final row = await Device.db.findFirstRow(
        session,
        where: (t) => t.fcmToken.equals(token),
      );
      if (row == null) return false;
      await Device.db.updateRow(
        session,
        row.copyWith(
          platform: platform,
          registeredAt: now,
          pairedDeviceId: pairedDeviceId,
        ),
      );
      return true;
    });
    if (await update()) return;
    try {
      await withSession(
        (session) => Device.db.insertRow(
          session,
          Device(
            platform: platform,
            fcmToken: token,
            registeredAt: now,
            pairedDeviceId: pairedDeviceId,
          ),
        ),
      );
    } on Object {
      // Registered meanwhile by another call: that row takes this one.
      if (!await update()) rethrow;
    }
  }

  /// Every device registered, the oldest registration first.
  Future<List<Device>> all() => withSession(
    (session) => Device.db.find(session, orderBy: (t) => t.registeredAt),
  );

  /// Forgets [fcmToken]'s device, as FCM no longer knows the token.
  Future<void> forget(String fcmToken) => withSession(
    (session) => Device.db.deleteWhere(
      session,
      where: (t) => t.fcmToken.equals(fcmToken),
    ),
  );
}
