import 'dart:io';
import 'dart:math';

import 'package:ruddr_client/local_server.dart' show hereKeyFileName;
import 'package:serverpod/serverpod.dart' show Session;

import '../generated/protocol.dart';
import '../loopback.dart' show fromThisMachine;
import '../team/tokens.dart' show newTokenSecret, tokenHashOf;
import '../whole_file.dart';

/// What tells the account Ruddr runs in from every other of this computer
/// (S956; SPEC §15), for the calls that take no token from here: the open
/// claim, a claim in another's place, a reset, `ruddr savings` and
/// `ruddr feedback`. 127.0.0.1 is every account's, so where a call comes from
/// says only that it's from this computer.
///
/// As it starts, the server writes a key in its data folder ([make]), a file
/// you alone can read: another at each start, so that one read once opens
/// nothing for long. Your app and the `ruddr` command read it there and send
/// it as their call's own token, which no other call takes.
final class HereKey {
  const HereKey._(this._hash);

  /// A development run's, whose folder is a checkout that no app looks in,
  /// and a test's: every caller on this computer has it.
  const HereKey.anyAccount() : _hash = null;

  /// Writes a new key in [folder], the installed server's data folder, by
  /// [writes], which a test names its own of. Where the folder can't be closed
  /// to other accounts, as on a drive that keeps no modes, the key is there
  /// all the same, as all that Ruddr keeps there is (S952), and [log] says
  /// that they can read it. One that can't be written, [log] says too: no app
  /// here pairs until a start that can.
  static Future<HereKey> make(
    String folder, {
    required void Function(String message) log,
    Future<void> Function(String path, String text, {bool yoursAlone}) writes =
        writeFileWhole,
  }) async {
    final key = newTokenSecret(Random.secure());
    final path = '$folder/$hereKeyFileName';
    String whyOf(FileSystemException error) =>
        error.osError?.message ?? error.message;
    try {
      try {
        await writes(path, '$key\n', yoursAlone: true);
      } on FileSystemException catch (error) {
        await writes(path, '$key\n', yoursAlone: false);
        log(
          'other accounts of this computer can read the key its apps pair by, '
          'in $folder: ${whyOf(error)}',
        );
      }
    } on FileSystemException catch (error) {
      log(
        'the key for this computer\'s apps isn\'t written in $folder: '
        '${whyOf(error)}; none of them pairs now',
      );
    }
    return HereKey._(tokenHashOf(key));
  }

  /// The SHA-256 of the key; null where every caller here has it.
  final String? _hash;

  /// Whether [session]'s call is of the account Ruddr runs in, on this
  /// computer: from here ([fromThisMachine]), with the key. A call with no
  /// request is the server's own.
  bool isYours(Session session) {
    if (!fromThisMachine(session)) return false;
    if (_hash == null || session.request == null) return true;
    final key = session.authenticationKey;
    return key != null && tokenHashOf(key) == _hash;
  }

  /// Refuses [session]'s call unless it [isYours]: with [elsewhere] for one
  /// from another computer, and for one from here by what it takes, as it
  /// may be another account's, or an app's or a command's from before the key.
  ///
  /// Throws [AgentException] `unauthorized`.
  void check(Session session, {required String elsewhere}) {
    if (isYours(session)) return;
    throw AgentException(
      kind: AgentErrorKind.unauthorized,
      message: fromThisMachine(session) ? _notYours : elsewhere,
    );
  }

  static const _notYours =
      'only the account that Ruddr runs in can do this. If this is that '
      'account, update Ruddr\'s app and try again';
}
