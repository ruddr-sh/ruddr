import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' show Random;
import 'dart:typed_data';
import 'dart:ui' show IsolateNameServer;

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, mapEquals;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ruddr_client/push_note.dart';

import '../model/asleep.dart';
import '../model/phone_pairing.dart';
import '../shell/window_place.dart' show writeWhole;
import 'linux_keyring.dart';
import 'phone_key.dart';
import 'reach.dart' show Reach;

/// Where this app keeps the token it was given at pairing (S269;
/// platform.md, *Answering as you*), whether you were told it paired, and
/// the note key its pushes are sealed to (SPEC §24). A phone that paired on
/// the Wi-Fi keeps its PC with it, as one entry (A314): no token is ever
/// kept without its PC, and the PC stays once its token is forgotten, where
/// a pushed code pairs the phone again.
abstract interface class TokenKeep {
  /// Whether it asks you something before it answers, as a Linux desktop's
  /// keyring left locked asks for its password (A542).
  ValueListenable<bool> get asks;

  /// The token kept; none before this app paired.
  Future<String?> read();

  /// Keeps [token], a new pairing's, which you weren't told of yet: with
  /// the PC kept, when there's one, as its push's code pairs a phone again
  /// at the PC it reaches. A phone paired again owes Google no forgetting
  /// ([owesForgetting]): its push token and its installation are this
  /// pairing's.
  Future<void> write(String token);

  /// Keeps [token] with [pc], as the phone pairs with [pc] on the Wi-Fi: as
  /// one entry, in place of what was kept, which you weren't told of yet.
  /// A phone paired again owes Google no forgetting, as with [write].
  Future<void> writePaired(String token, PairedPc pc);

  /// Forgets the token: the server no longer takes it. The PC stays.
  Future<void> clear();

  /// Whether you were told this app paired since its token was kept.
  Future<bool> told();

  /// Notes that you were told this app paired.
  Future<void> tell();

  /// The PC the phone paired with on the Wi-Fi (A309); none for a desktop,
  /// or a phone that paired at its build's address.
  Future<PairedPc?> readPc();

  /// Keeps [pc] in place of the PC kept, with its token, as the machine's
  /// info renames it; nothing while none is kept.
  Future<void> writePc(PairedPc pc);

  /// This app's note key pair (SPEC §24): the one kept, else a new one,
  /// kept now. A new pairing, or a token forgotten, keeps it.
  Future<NoteKeyPair> noteKey();

  /// The note key pair kept; none before [noteKey] first made one, or when
  /// what's kept isn't one.
  Future<NoteKeyPair?> keptNoteKey();

  /// The phone's own key (anywhere.md, *How the two meet*; A331): the one
  /// kept, or, the first time, one made now and kept. Nothing forgets it,
  /// neither a token forgotten nor a new pairing: it's the phone's, not a
  /// pairing's.
  Future<PhoneKey> phoneKey();

  /// Where Anywhere last reached the server whose EndpointId is [server]
  /// (anywhere.md, *What ruddr.sh does*; A332); none before it did, or for
  /// another server than the one it reached last.
  Future<AnywhereAt?> anywhereAt(String server);

  /// Keeps [at] as where Anywhere last reached [server], in place of what
  /// was kept.
  Future<void> keepAnywhereAt(String server, AnywhereAt at);

  /// The key this phone seals what it keeps of your chats with (A619;
  /// chat.md, *The phone keeps your chats as you last saw them*): the one
  /// kept, else a new one, kept now. It goes with the pairing, and what it
  /// sealed can't be read from then on.
  Future<Uint8List> copyKey();

  /// Forgets [copyKey], as the pairing whose chats it seals ends.
  Future<void> forgetCopyKey();

  /// The host of the way the phone last reached its PC by (A616), Anywhere's
  /// included: the one its next start asks at once. None before it did.
  Future<String?> lastWay();

  /// Keeps [host] as the way the phone last reached its PC by.
  Future<void> keepLastWay(String host);

  /// The last word this phone heard that its computer goes to sleep (S892;
  /// loading.md, *Your computer asleep*), behind the app too; none before one.
  Future<ComputerAsleep?> asleepWord();

  /// Keeps [word] in place of the one before it, unless it's the older of the
  /// two ([ComputerAsleep.follows]), as by a push that comes late. A new
  /// pairing forgets it.
  Future<void> keepAsleepWord(ComputerAsleep word);

  /// Until when those words are over ([Reach.wordsOver]): kept apart from
  /// them, as the app alone writes it, and the push handler, on an isolate of
  /// its own, them. A new pairing forgets it, as another computer's clock may
  /// be behind.
  Future<DateTime?> asleepWordsOver();

  /// Keeps [until] as that time.
  Future<void> keepAsleepWordsOver(DateTime until);

  /// Whether the phone still owes Google its forgetting (L497): a pairing
  /// ended, owing it from before its token went, and its push token and
  /// its installation at Firebase weren't both deleted yet, as with no
  /// network then, nor was a pairing kept since.
  Future<bool> owesForgetting();

  /// Keeps whether the phone owes Google its forgetting ([owesForgetting]).
  Future<void> oweForgetting(bool owed);
}

/// Where Anywhere reached a server (A332): the [relays] and the direct
/// addresses, as `host:port`, it dialled it at.
typedef AnywhereAt = ({List<String> relays, List<String> directs});

/// The token in this device's own keychain, through flutter_secure_storage:
/// Android's Keystore, an iPhone's and the Mac's Keychain, Windows'
/// Credential Manager; or, on Linux, its Secret Service, asked over D-Bus
/// ([LinuxKeyring]; A542), and where that one doesn't open, a file you alone
/// can read ([KeyringOrFile]). No agent is
/// given it, and the server keeps its
/// hash alone. A phone's PC and its token are one entry, written at once,
/// and what's tidied after a write never undoes it.
final class KeychainTokens implements TokenKeep {
  KeychainTokens([FlutterSecureStorage? storage])
    : _storage = Keychain(storage ?? deviceKeychain);

  /// The token in [keyring], a Linux desktop's Secret Service, or in [file]
  /// while that one doesn't open (A537).
  KeychainTokens.onLinux(File file, [KeptEntries? keyring])
    : _storage = KeyringOrFile(keyring ?? LinuxKeyring(), file);

  @override
  ValueListenable<bool> get asks => _storage.asks;

  /// This device's own keychain.
  static const deviceKeychain = FlutterSecureStorage(
    // The login keychain, which needs no entitlement an unsigned
    // build lacks: another app asks you before it reads it.
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  final KeptEntries _storage;

  /// A token with no PC, a desktop's or a phone's at its build's address.
  static const _token = 'ruddr.pairing.token';
  static const _told = 'ruddr.pairing.told';
  static const _noteKey = 'ruddr.note.key';

  /// Where an iPhone keeps its note key (S551): in the App Group's
  /// keychain, which Ruddr's Notification Service Extension reads it from
  /// to open each push (ios/RuddrPush), from the phone's first unlock on,
  /// as a push may come while it's locked, and on this phone alone. Its
  /// other entries stay the app's own.
  static const noteKeyOnIPhone = IOSOptions(
    groupId: 'group.sh.ruddr.app',
    accessibility: KeychainAccessibility.first_unlock_this_device,
  );

  /// A PC paired with on the Wi-Fi with its token, as one entry: the PC
  /// alone once its token is forgotten.
  static const _paired = 'ruddr.pairing.pc';

  /// The phone's own key, an entry of its own.
  static const _phoneKey = 'ruddr.phone.key';

  /// Where Anywhere last reached its server, and which server that was.
  static const _anywhereAt = 'ruddr.anywhere.at';

  /// The host of the way the phone last reached its PC by.
  static const _lastWay = 'ruddr.phone.way';

  /// The last word that the phone's computer sleeps, and until when such words
  /// are over.
  static const _asleep = 'ruddr.asleep';
  static const _asleepOver = 'ruddr.asleep.over';

  /// How an iPhone keeps both: a push brings the word while the phone is
  /// locked, and the app, still running, reads the two together then.
  static const _whileLocked = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  );

  /// Whether the phone owes Google its forgetting.
  static const _forgettingOwed = 'ruddr.push.forgetting-owed';

  /// The key of what the phone keeps of your chats.
  static const _copyKey = 'ruddr.chats.key';

  /// What was asked of it last ([_copyKeyStep]).
  Future<void> _copyKeySteps = Future.value();

  /// The phone's key as this keychain read or made it: two claims that ask
  /// at once, as Scan reopened while its first claims, are given the same.
  Future<PhoneKey>? _key;

  Future<_Paired?> _readPaired() async =>
      _Paired.read(await _storage.read(key: _paired));

  @override
  Future<String?> read() async => switch (await _readPaired()) {
    final paired? => paired.token,
    null => await _storage.read(key: _token),
  };

  @override
  Future<void> write(String token) async {
    await _storage.delete(key: _told);
    if (await _readPaired() case final paired?) {
      await _storage.write(key: _paired, value: _Paired(token, paired.pc).kept);
    } else {
      await _storage.write(key: _token, value: token);
    }
    await _storage.delete(key: _forgettingOwed);
  }

  @override
  Future<void> writePaired(String token, PairedPc pc) async {
    // The pairing first, whole: what's after it only tidies, and a tidy
    // that fails leaves it kept.
    await _storage.write(key: _paired, value: _Paired(token, pc).kept);
    try {
      await _storage.delete(key: _told);
      await _storage.delete(key: _token);
      await _storage.delete(key: _forgettingOwed);
      await _storage.delete(key: _asleep);
      await _storage.delete(key: _asleepOver);
    } catch (_) {
      // The pairing's entry is read before either.
    }
  }

  @override
  Future<void> clear() async {
    if (await _readPaired() case final paired?) {
      await _storage.write(key: _paired, value: _Paired(null, paired.pc).kept);
    }
    await _storage.delete(key: _token);
    await _storage.delete(key: _told);
  }

  @override
  Future<bool> told() async => await _storage.read(key: _told) != null;

  @override
  Future<void> tell() => _storage.write(key: _told, value: '1');

  @override
  Future<PairedPc?> readPc() async => (await _readPaired())?.pc;

  @override
  Future<void> writePc(PairedPc pc) async {
    final paired = await _readPaired();
    if (paired == null) return;
    await _storage.write(key: _paired, value: _Paired(paired.token, pc).kept);
  }

  @override
  Future<NoteKeyPair> noteKey() async {
    if (await keptNoteKey() case final kept?) return kept;
    final made = NoteKeyPair.generate();
    await _storage.write(
      key: _noteKey,
      value: made.text,
      iOptions: noteKeyOnIPhone,
    );
    return made;
  }

  @override
  Future<NoteKeyPair?> keptNoteKey() async {
    final text = await _storage.read(key: _noteKey, iOptions: noteKeyOnIPhone);
    return text == null ? null : NoteKeyPair.fromText(text);
  }

  @override
  Future<PhoneKey> phoneKey() {
    if (_key case final known?) return known;
    final reading = _key = _keptOrMade();
    // One the keychain failed is asked for again next time.
    reading.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_key, reading)) _key = null;
      },
    );
    return reading;
  }

  Future<PhoneKey> _keptOrMade() async {
    final kept = await PhoneKey.read(await _storage.read(key: _phoneKey));
    if (kept != null) return kept;
    final made = await PhoneKey.make();
    await _storage.write(key: _phoneKey, value: made.kept);
    return made;
  }

  @override
  Future<AnywhereAt?> anywhereAt(String server) async {
    final kept = await _storage.read(key: _anywhereAt);
    if (kept == null) return null;
    try {
      return switch (jsonDecode(kept)) {
        {
          'server': final String keptFor,
          'relays': final List<Object?> relays,
          'directs': final List<Object?> directs,
        }
            when keptFor == server =>
          (
            relays: [for (final relay in relays) '$relay'],
            directs: [for (final direct in directs) '$direct'],
          ),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  @override
  Future<Uint8List> copyKey() => _copyKeyStep(() async {
    final kept = copyKeyOf(await _storage.read(key: _copyKey));
    if (kept != null) return kept;
    final made = newCopyKey();
    await _storage.write(key: _copyKey, value: base64Url.encode(made));
    return made;
  });

  @override
  Future<void> forgetCopyKey() =>
      _copyKeyStep(() => _storage.delete(key: _copyKey));

  /// Asks the keychain for the copy's key, or forgets it, once all asked of
  /// it before is done: the first chats kept and the first picture, which ask
  /// at once, are given the one key made.
  Future<T> _copyKeyStep<T>(Future<T> Function() step) {
    final done = _copyKeySteps.then((_) => step());
    _copyKeySteps = done.then((_) {}, onError: (_) {});
    return done;
  }

  @override
  Future<String?> lastWay() => _storage.read(key: _lastWay);

  @override
  Future<void> keepLastWay(String host) =>
      _storage.write(key: _lastWay, value: host);

  @override
  Future<ComputerAsleep?> asleepWord() async {
    final kept = await _storage.read(key: _asleep, iOptions: _whileLocked);
    if (kept == null) return null;
    try {
      return ComputerAsleep.fromJson(jsonDecode(kept));
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> keepAsleepWord(ComputerAsleep word) {
    final kept = _asleepSteps.then((_) async {
      if (await asleepWord() case final before? when !word.follows(before)) {
        return;
      }
      await _storage.write(
        key: _asleep,
        value: jsonEncode(word.json),
        iOptions: _whileLocked,
      );
    });
    _asleepSteps = kept.then((_) {}, onError: (_) {});
    return kept;
  }

  /// The word this isolate keeps, after the one before it: each push is handled
  /// with a keychain of its own, and two may come at once.
  static Future<void> _asleepSteps = Future.value();

  @override
  Future<DateTime?> asleepWordsOver() async => switch (int.tryParse(
    await _storage.read(key: _asleepOver, iOptions: _whileLocked) ?? '',
  )) {
    final until? => DateTime.fromMicrosecondsSinceEpoch(until),
    null => null,
  };

  @override
  Future<void> keepAsleepWordsOver(DateTime until) => _storage.write(
    key: _asleepOver,
    value: '${until.microsecondsSinceEpoch}',
    iOptions: _whileLocked,
  );

  @override
  Future<bool> owesForgetting() async =>
      await _storage.read(key: _forgettingOwed) != null;

  @override
  Future<void> oweForgetting(bool owed) => owed
      ? _storage.write(key: _forgettingOwed, value: '1')
      : _storage.delete(key: _forgettingOwed);

  @override
  Future<void> keepAnywhereAt(String server, AnywhereAt at) => _storage.write(
    key: _anywhereAt,
    value: jsonEncode({
      'server': server,
      'relays': at.relays,
      'directs': at.directs,
    }),
  );
}

/// What a device keeps for this app out of others' sight, each entry by its
/// key.
abstract interface class KeptEntries {
  /// Whether it asks you something before it answers.
  ValueListenable<bool> get asks;

  Future<String?> read({required String key, IOSOptions? iOptions});

  Future<void> write({
    required String key,
    required String value,
    IOSOptions? iOptions,
  });

  Future<void> delete({required String key});
}

/// The entries of the device's keychain.
final class Keychain implements KeptEntries {
  const Keychain(this._storage);

  final FlutterSecureStorage _storage;

  /// The plugin doesn't say when a system asks.
  @override
  ValueListenable<bool> get asks => _never;
  static final _never = ValueNotifier(false);

  @override
  Future<String?> read({required String key, IOSOptions? iOptions}) =>
      _storage.read(key: key, iOptions: iOptions);

  @override
  Future<void> write({
    required String key,
    required String value,
    IOSOptions? iOptions,
  }) => _storage.write(key: key, value: value, iOptions: iOptions);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);
}

/// The entries of a Linux desktop's keyring, or of [_file], which you alone
/// can read, as `gh` keeps its own, while the keyring doesn't open (A537;
/// platform.md, *Answering as you*): the machine has none, or yours is
/// locked and you cancelled its question.
///
/// Which of the two it is, it asks once a run: a keyring you left locked asks
/// for your password at each ask, so a run asks nothing more of one that
/// didn't open. What the file holds is there at once, with nothing asked
/// first (A542), and goes into the keyring at the first run that opens it,
/// over what that one held, which is older; then the file goes.
final class KeyringOrFile implements KeptEntries {
  KeyringOrFile(this._keyring, this._file);

  final KeptEntries _keyring;
  final File _file;

  @override
  ValueListenable<bool> get asks => _keyring.asks;

  /// Done once it's known which of the two keeps the entries.
  late final Future<void> _found = _look();

  /// What the file holds, as this run keeps it: none while it's the keyring
  /// that keeps the entries.
  Map<String, String>? _filed;

  /// The file's writes, one at a time.
  var _writing = Future<void>.value();

  Future<void> _look() async {
    final filed = await _readFile();
    if (filed.isNotEmpty) {
      _filed = filed;
      return unawaited(_moves(filed));
    }
    try {
      // Any entry opens it, or has it ask you to.
      await _keyring.read(key: KeychainTokens._token);
    } on Exception {
      _filed = filed;
    }
  }

  /// Moves what the file holds, [filed], into the keyring, with what changes
  /// in it meanwhile; it stays where it is when the keyring doesn't open.
  Future<void> _moves(Map<String, String> filed) async {
    var moved = <String, String>{};
    try {
      while (!mapEquals(moved, filed)) {
        final now = {...filed};
        for (final key in moved.keys) {
          if (!now.containsKey(key)) await _keyring.delete(key: key);
        }
        for (final MapEntry(:key, :value) in now.entries) {
          if (moved[key] != value) await _keyring.write(key: key, value: value);
        }
        moved = now;
      }
    } on Exception {
      return;
    }
    _filed = null;
    await _write(const {});
  }

  Future<Map<String, String>> _readFile() async {
    try {
      return {
        for (final MapEntry(:key, :value)
            in (jsonDecode(await _file.readAsString()) as Map<String, Object?>)
                .entries)
          if (value is String) key: value,
      };
    } on Object {
      // None there, or not one it wrote: it holds nothing.
      return {};
    }
  }

  /// Does [inKeyring], or, where the keyring didn't open, or doesn't any
  /// more, [inFile] with what the file holds.
  Future<T> _either<T>(
    Future<T> Function() inKeyring,
    Future<T> Function(Map<String, String> filed) inFile,
  ) async {
    await _found;
    if (_filed case final filed?) return inFile(filed);
    try {
      return await inKeyring();
    } on Exception {
      return inFile(_filed ??= {});
    }
  }

  /// Writes what the file holds now, or removes it where that's nothing. A
  /// file that can't be written keeps nothing past this run, whose entries
  /// stand all the same.
  Future<void> _write(Map<String, String> filed) =>
      _writing = _writing.then((_) async {
        try {
          if (filed.isNotEmpty) {
            await writeWhole(_file, jsonEncode(filed), yoursAlone: true);
          } else if (await _file.exists()) {
            await _file.delete();
          }
        } on FileSystemException {
          // As a disk that's full, or a folder that isn't yours.
        }
      });

  @override
  Future<String?> read({required String key, IOSOptions? iOptions}) =>
      _either(() => _keyring.read(key: key), (filed) async => filed[key]);

  @override
  Future<void> write({
    required String key,
    required String value,
    IOSOptions? iOptions,
  }) => _either(() => _keyring.write(key: key, value: value), (filed) {
    filed[key] = value;
    return _write(filed);
  });

  @override
  Future<void> delete({required String key}) =>
      _either(() => _keyring.delete(key: key), (filed) async {
        if (filed.remove(key) != null) await _write(filed);
      });
}

/// A PC paired with on the Wi-Fi and the token it gave, as the keychain
/// keeps them, in one entry; the PC alone once its token is forgotten.
final class _Paired {
  const _Paired(this.token, this.pc);

  final String? token;
  final PairedPc pc;

  String get kept => jsonEncode({'token': token, 'pc': pc.json});

  /// What [kept] wrote, read back: none for anything else.
  static _Paired? read(String? kept) {
    if (kept == null) return null;
    try {
      return switch (jsonDecode(kept)) {
        {'token': final String? token, 'pc': final Object? pc} =>
          switch (PairedPc.fromJson(pc)) {
            final pc? => _Paired(token, pc),
            null => null,
          },
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }
}

/// A token kept in memory alone, for a test, and the PC paired with on the
/// Wi-Fi, [pc], kept with it, and kept once its token is forgotten; and a
/// note key, made as it's first asked for.
final class MemoryTokens implements TokenKeep {
  MemoryTokens([this._token, this.pc, this.key]);

  String? _token;
  var _told = false;
  NoteKeyPair? _noteKey;

  /// The PC kept.
  PairedPc? pc;

  @override
  final ValueNotifier<bool> asks = ValueNotifier(false);

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async {
    _token = token;
    _told = false;
    forgettingOwed = false;
  }

  @override
  Future<void> writePaired(String token, PairedPc pc) async {
    _token = token;
    this.pc = pc;
    _told = false;
    forgettingOwed = false;
    asleep = null;
    asleepOver = null;
  }

  @override
  Future<void> clear() async {
    _token = null;
    _told = false;
  }

  @override
  Future<bool> told() async => _told;

  @override
  Future<void> tell() async => _told = true;

  @override
  Future<PairedPc?> readPc() async => pc;

  @override
  Future<void> writePc(PairedPc pc) async {
    if (this.pc != null) this.pc = pc;
  }

  @override
  Future<NoteKeyPair> noteKey() async => _noteKey ??= NoteKeyPair.generate();

  @override
  Future<NoteKeyPair?> keptNoteKey() async => _noteKey;

  /// The phone's key kept.
  PhoneKey? key;

  Future<PhoneKey>? _making;

  @override
  Future<PhoneKey> phoneKey() async =>
      key ??= await (_making ??= PhoneKey.make());

  /// The key of what the phone keeps of your chats; none before [copyKey]
  /// first made one, or once it's forgotten.
  Uint8List? copy;

  @override
  Future<Uint8List> copyKey() async => copy ??= newCopyKey();

  @override
  Future<void> forgetCopyKey() async => copy = null;

  /// Where Anywhere last reached its server, and which server that was.
  ({String server, AnywhereAt at})? anywhere;

  @override
  Future<AnywhereAt?> anywhereAt(String server) async => switch (anywhere) {
    (server: final keptFor, :final at) when keptFor == server => at,
    _ => null,
  };

  @override
  Future<void> keepAnywhereAt(String server, AnywhereAt at) async {
    anywhere = (server: server, at: at);
    _anywhereKept.add(at);
  }

  /// The host of the way the phone last reached its PC by.
  String? way;

  @override
  Future<String?> lastWay() async => way;

  @override
  Future<void> keepLastWay(String host) async => way = host;

  /// The last word that its computer sleeps, and until when such words are
  /// over.
  ComputerAsleep? asleep;
  DateTime? asleepOver;

  @override
  Future<ComputerAsleep?> asleepWord() async => asleep;

  @override
  Future<void> keepAsleepWord(ComputerAsleep word) async {
    if (asleep case final before? when !word.follows(before)) return;
    asleep = word;
  }

  @override
  Future<DateTime?> asleepWordsOver() async => asleepOver;

  @override
  Future<void> keepAsleepWordsOver(DateTime until) async => asleepOver = until;

  /// Whether the phone owes Google its forgetting.
  var forgettingOwed = false;

  @override
  Future<bool> owesForgetting() async => forgettingOwed;

  @override
  Future<void> oweForgetting(bool owed) async => forgettingOwed = owed;

  /// Each place Anywhere keeps, as it keeps it.
  Stream<AnywhereAt> get anywhereKept => _anywhereKept.stream;
  final _anywhereKept = StreamController<AnywhereAt>.broadcast(sync: true);
}

/// A token kept behind the app in front (S269), as the phone's push handler
/// keeps the one its pushed code paired it with, on an isolate of its own:
/// told to the app in front, which reads its keychain only as it starts and
/// as its watch says.
abstract final class KeptBehind {
  /// The name the app in front hears it under.
  static const portName = 'ruddr.pairing.kept';

  /// Tells the app in front, while it runs, that a token was kept: once
  /// it's written.
  static void tell() => _tellOn(portName);

  /// What [tell] says, in the app in front, from the moment it's listened
  /// to until it's cancelled.
  static Stream<void> heard() => _heardOn(portName);
}

/// The word that the phone's computer sleeps, kept by a push
/// ([TokenKeep.keepAsleepWord]): told to the app while it runs, as
/// [KeptBehind] tells a token's.
abstract final class AsleepBehind {
  /// The name the app hears it under.
  static const portName = 'ruddr.asleep.kept';

  /// Tells the app, while it runs, that the word was kept: once it's written.
  static void tell() => _tellOn(portName);

  /// What [tell] says, from the moment it's listened to until it's cancelled.
  static Stream<void> heard() => _heardOn(portName);
}

/// Tells whoever hears [portName] in this process, on whichever isolate.
void _tellOn(String portName) =>
    IsolateNameServer.lookupPortByName(portName)?.send(null);

/// What [_tellOn] tells on [portName], from the moment it's listened to until
/// it's cancelled.
Stream<void> _heardOn(String portName) {
  ReceivePort? port;
  late final StreamController<void> out;
  out = StreamController<void>(
    onListen: () {
      final listening = port = ReceivePort();
      IsolateNameServer.removePortNameMapping(portName);
      IsolateNameServer.registerPortWithName(listening.sendPort, portName);
      listening.listen((_) => out.add(null));
    },
    onCancel: () {
      final listening = port;
      if (listening == null) return;
      // A later listener's name stays its own.
      if (IsolateNameServer.lookupPortByName(portName) == listening.sendPort) {
        IsolateNameServer.removePortNameMapping(portName);
      }
      listening.close();
    },
  );
  return out.stream;
}

/// A new key for what a phone keeps of your chats ([TokenKeep.copyKey]), from
/// a secure random source.
Uint8List newCopyKey() {
  final random = Random.secure();
  return Uint8List.fromList([
    for (var n = 0; n < _copyKeyBytes; n++) random.nextInt(256),
  ]);
}

/// The key [kept] holds; none for anything but one's bytes.
Uint8List? copyKeyOf(String? kept) {
  if (kept == null) return null;
  try {
    final key = base64Url.decode(base64Url.normalize(kept));
    return key.length == _copyKeyBytes ? key : null;
  } on FormatException {
    return null;
  }
}

const _copyKeyBytes = 32;

/// What names an app's pairing with its server, by the [token] it holds of
/// it: never the token itself.
String pairingNameOf(String token) => '${sha256.convert(utf8.encode(token))}';
