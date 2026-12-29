import '../agents/agent_service.dart' show WithSession;
import '../agents/owner_voice.dart' show OwnerVoice;
import '../generated/protocol.dart';
import '../server_clock.dart';

/// The phones a call is pushed to (SPEC §11, §24; S51), one `device` row per
/// FCM token, kept until FCM says the token is unregistered.
final class Devices {
  Devices({required this.withSession});

  final WithSession withSession;

  /// Registers [fcmToken], a [platform] app's, as the paired app
  /// [pairedDeviceId] registers it (S269), with its phone's [noteKey]
  /// (S449): one row per token, its platform, time, paired app and key the
  /// latest registration's, an older app's, which sends no key, keeping
  /// it null.
  ///
  /// It writes only while [pairedDeviceId]'s pairing stands, read in the
  /// same transaction as its write: a reset (Pairing.reset) comes either
  /// after it, and forgets its link and key, or before it, and refuses it,
  /// as it refuses a call that comes once its app is unpaired. One written
  /// in that transaction holds the database's one writer, so another
  /// register of its token comes before it or after.
  ///
  /// Throws [AgentException] `invalid` for an empty token, and
  /// `unauthorized` once [pairedDeviceId]'s pairing is gone.
  Future<void> register(
    DevicePlatform platform,
    String fcmToken, {
    int? pairedDeviceId,
    String? noteKey,
  }) async {
    final token = fcmToken.trim();
    if (token.isEmpty) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'name the device\'s FCM token',
      );
    }
    final now = serverNow().toUtc();
    await withSession(
      (session) => session.db.transaction((transaction) async {
        if (pairedDeviceId != null &&
            await PairedDevice.db.findById(
                  session,
                  pairedDeviceId,
                  transaction: transaction,
                ) ==
                null) {
          throw AgentException(
            kind: AgentErrorKind.unauthorized,
            message: OwnerVoice.refusal,
          );
        }
        final row = await Device.db.findFirstRow(
          session,
          where: (t) => t.fcmToken.equals(token),
          transaction: transaction,
        );
        if (row == null) {
          await Device.db.insertRow(
            session,
            Device(
              platform: platform,
              fcmToken: token,
              registeredAt: now,
              pairedDeviceId: pairedDeviceId,
              noteKey: noteKey,
            ),
            transaction: transaction,
          );
        } else {
          await Device.db.updateRow(
            session,
            row.copyWith(
              platform: platform,
              registeredAt: now,
              pairedDeviceId: pairedDeviceId,
              noteKey: noteKey,
            ),
            transaction: transaction,
          );
        }
      }),
    );
  }

  /// The note key [fcmToken]'s device holds now (S449): none for one that
  /// gave none, or whose pairing was reset since, nor for one forgotten.
  Future<String?> noteKeyOf(String fcmToken) => withSession(
    (session) async => (await Device.db.findFirstRow(
      session,
      where: (t) => t.fcmToken.equals(fcmToken),
    ))?.noteKey,
  );

  /// Every device registered, the oldest registration first.
  Future<List<Device>> all() => withSession(
    (session) => Device.db.find(session, orderBy: (t) => t.registeredAt),
  );

  /// The ids of the devices the paired app [pairedDeviceId] registered: its
  /// phone's, one for each token FCM gave it and hasn't dropped since.
  Future<List<int>> ofApp(int pairedDeviceId) => withSession(
    (session) async => [
      for (final device in await Device.db.find(
        session,
        where: (t) => t.pairedDeviceId.equals(pairedDeviceId),
      ))
        device.id!,
    ],
  );

  /// Forgets [fcmToken]'s device, as FCM no longer knows the token.
  Future<void> forget(String fcmToken) => withSession(
    (session) => Device.db.deleteWhere(
      session,
      where: (t) => t.fcmToken.equals(fcmToken),
    ),
  );
}
