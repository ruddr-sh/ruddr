import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../process_tree.dart';
import '../starts/limits.dart';

/// The certificate the Wi-Fi listener serves https with (S448; phone.md,
/// On your own Wi-Fi; phone-net/p1 A), which a phone pins by its [key],
/// the SHA-256 its pairing QR carries, so nobody else on the Wi-Fi reads
/// its token. Ruddr makes it once, in its data folder, and keeps it across
/// restarts: a new one would leave every phone paired before refusing it.
final class WifiCertificate {
  WifiCertificate._(this._chain, this._privateKey, this.key);

  /// The folder of the data folder it's kept in.
  static const folderName = 'wifi';

  /// Its files there: the certificate and its private key, as PEM.
  static const certificateName = 'certificate.pem';
  static const privateKeyName = 'key.pem';

  /// The years it stands for: as long as Ruddr may, since the phone takes
  /// it by its key, never by its dates.
  static const _days = 36500;

  final List<int> _chain;
  final List<int> _privateKey;

  /// The SHA-256 of the certificate, its DER bytes, in lowercase hex: what
  /// a phone checks the listener's certificate by.
  final String key;

  /// The TLS the listener serves with: this certificate alone.
  SecurityContext get context => SecurityContext(withTrustedRoots: false)
    ..useCertificateChainBytes(_chain)
    ..usePrivateKeyBytes(_privateKey);

  /// The one in [dataFolder]'s [folderName], made first with [openssl],
  /// its full path, when there's none: in a folder of its own beside it,
  /// then moved in whole, so a stop midway leaves none. Each made is
  /// logged to [log].
  ///
  /// Null, logged, when it can't be read or made: without [openssl], or
  /// when it fails, or takes more than [within].
  static Future<WifiCertificate?> inFolder(
    String dataFolder, {
    required String? openssl,
    void Function(String message)? log,
    Duration within = answersWithin,
  }) async {
    final folder = Directory('$dataFolder/$folderName');
    try {
      if (!await File('${folder.path}/$certificateName').exists() ||
          !await File('${folder.path}/$privateKeyName').exists()) {
        if (openssl == null) {
          log?.call(
            'no certificate in ${folder.path}, and no openssl to make one: '
            'a phone on your Wi-Fi can\'t reach Ruddr',
          );
          return null;
        }
        if (!await _make(folder, openssl, log, within)) return null;
      }
      return await _read(folder);
    } on Object catch (error) {
      log?.call('the certificate in ${folder.path} can\'t be read: $error');
      return null;
    }
  }

  static Future<bool> _make(
    Directory folder,
    String openssl,
    void Function(String message)? log,
    Duration within,
  ) async {
    final part = Directory('${folder.path}.part');
    if (await part.exists()) await part.delete(recursive: true);
    await part.create(recursive: true);
    final arguments = [
      'req',
      '-x509',
      '-newkey',
      'rsa:2048',
      '-nodes',
      '-keyout',
      '${part.path}/$privateKeyName',
      '-out',
      '${part.path}/$certificateName',
      '-days',
      '$_days',
      '-subj',
      '/CN=Ruddr',
    ];
    String? why;
    try {
      final made = await ranWithin(
        await Process.start(openssl, arguments),
        within,
        executable: openssl,
        arguments: arguments,
      );
      if (made.exitCode != 0) why = '${made.stderr}'.trim();
    } on ProcessException catch (error) {
      why = error.message;
    }
    if (why != null) {
      log?.call(
        'openssl couldn\'t make the Wi-Fi listener\'s certificate: $why',
      );
      await part.delete(recursive: true);
      return false;
    }
    if (await folder.exists()) await folder.delete(recursive: true);
    await part.rename(folder.path);
    log?.call('made the Wi-Fi listener\'s certificate in ${folder.path}');
    return true;
  }

  static Future<WifiCertificate> _read(Directory folder) async {
    final chain = await File('${folder.path}/$certificateName').readAsBytes();
    final privateKey = await File(
      '${folder.path}/$privateKeyName',
    ).readAsBytes();
    final pem = RegExp(
      r'-----BEGIN CERTIFICATE-----([^-]+)-----END CERTIFICATE-----',
    ).firstMatch(latin1.decode(chain));
    if (pem == null) {
      throw const FormatException('it holds no PEM certificate');
    }
    final der = base64.decode(pem[1]!.replaceAll(RegExp(r'\s'), ''));
    return WifiCertificate._(chain, privateKey, '${sha256.convert(der)}');
  }
}

/// What Pair a phone says where Ruddr can't make its certificate, as the
/// machine has no openssl.
const pairingNeedsOpenssl =
    'Ruddr needs openssl to pair a phone, and it isn\'t installed. Install '
    'it, then restart your PC.';
