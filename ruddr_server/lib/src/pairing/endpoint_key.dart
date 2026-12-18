import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:ruddr_client/endpoint_id.dart';

import '../whole_file.dart';

/// The key of this server's Anywhere endpoint (S477; anywhere.md, How the
/// two meet; anywhere/p1 A): an Ed25519 key, whose public key is the
/// server's EndpointId, which a phone dials and a pairing's QR and a
/// claim's answer name ([id]). Ruddr makes it once, in its data folder,
/// beside the Wi-Fi listener's certificate (WifiCertificate), and keeps it
/// across restarts and pairing resets: it's the machine's, not a phone's,
/// and a new one would leave every phone paired before unable to reach
/// it.
final class EndpointKey {
  EndpointKey._(this.secret, this.id);

  /// The folder of the data folder it's kept in, its own: the listener's
  /// is made again whole when its certificate is.
  static const folderName = 'anywhere';

  /// Its file there: its 32 bytes, readable by you alone.
  static const fileName = 'endpoint.key';

  /// How many bytes it is: the Ed25519 seed iroh loads as an endpoint's
  /// secret key.
  static const length = 32;

  /// Its 32 bytes, the Ed25519 seed Anywhere's endpoint binds with
  /// (S479; AnywhereEndpoint).
  final List<int> secret;

  /// Its public key, the EndpointId, as base64url, its 43 characters with
  /// no padding.
  final String id;

  /// The one in [dataFolder]'s [folderName], made first when there's none:
  /// through a part file, readable by you alone before its bytes go in, so
  /// a stop midway leaves none. Each made is logged to [log].
  ///
  /// Null, logged, when it can't be read or made: as when its file holds
  /// anything but [length] bytes, which it never makes again.
  static Future<EndpointKey?> inFolder(
    String dataFolder, {
    void Function(String message)? log,
  }) async {
    final file = File('$dataFolder/$folderName/$fileName');
    try {
      if (!await file.exists()) {
        final made = await Ed25519().newKeyPair();
        await writeBytesWhole(
          file.path,
          await made.extractPrivateKeyBytes(),
          yoursAlone: true,
        );
        log?.call('made the Anywhere endpoint\'s key in ${file.path}');
      }
      final secret = await file.readAsBytes();
      if (secret.length != length) {
        throw FormatException('it holds ${secret.length} bytes, not $length');
      }
      final public = await (await Ed25519().newKeyPairFromSeed(
        secret,
      )).extractPublicKey();
      return EndpointKey._(secret, endpointIdOf(public.bytes));
    } on Object catch (error) {
      log?.call('the endpoint\'s key in ${file.path} can\'t be read: $error');
      return null;
    }
  }

  /// [id], an EndpointId as [endpointIdOf] writes it, as the relays and
  /// ruddr.sh write one (S480; anywhere.md, What ruddr.sh does): its 32
  /// bytes in lowercase hex, 64 characters. Null for one that isn't an
  /// EndpointId ([isEndpointId]).
  static String? hexOf(String id) {
    if (!isEndpointId(id)) return null;
    final bytes = base64Url.decode(base64Url.normalize(id));
    return [
      for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0'),
    ].join();
  }
}
