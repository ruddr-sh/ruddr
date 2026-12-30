import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;

import '../shell/window_place.dart' show keptFileHere;
import 'as_told.dart';
import 'token_keep.dart';

// Your chats on your phone as you last saw them (A619; chat.md, *The phone
// keeps your chats as you last saw them*): what its server last told it
// ([AsTold]), written as Ruddr goes behind, and told again as it starts, so
// that Ruddr opens on it with a signal or none. The server alone says what of
// it still holds, by the marks each chat came with (SPEC §12.4).

/// Seals what a phone keeps, so that only this app on this phone reads it:
/// under the key in its keychain ([TokenKeep.copyKey]), and as [name]'s
/// alone, so that nothing kept passes for something else.
///
/// It's ChaCha20 with Poly1305, the faster of the library's for what no
/// phone's processor does for it, and what it sealed fails to open where a
/// byte of it is gone.
final class Seal {
  const Seal(this.key);

  final Uint8List key;

  static final _cipher = Chacha20.poly1305Aead();

  Future<Uint8List> seals(List<int> clear, {required String name}) async {
    final box = await _cipher.encrypt(
      clear,
      secretKey: SecretKeyData(key),
      aad: utf8.encode(name),
    );
    return box.concatenation();
  }

  /// What [sealed] holds; null for what isn't whole, or was sealed under
  /// another key or as another's.
  Future<Uint8List?> opens(Uint8List sealed, {required String name}) async {
    final nonce = _cipher.nonceLength;
    final mac = _cipher.macAlgorithm.macLength;
    if (sealed.length < nonce + mac) return null;
    try {
      return Uint8List.fromList(
        await _cipher.decrypt(
          SecretBox.fromConcatenation(
            sealed,
            nonceLength: nonce,
            macLength: mac,
          ),
          secretKey: SecretKeyData(key),
          aad: utf8.encode(name),
        ),
      );
    } on SecretBoxAuthenticationError {
      return null;
    }
  }
}

/// What the phone kept, as a Ruddr that starts reads it: its [lists], for
/// its first frame, and the [chats] that come after it.
final class KeptCopy {
  const KeptCopy(this.lists, {required this.past, required this.chats});

  final ListsAsTold lists;

  /// The decisions that aren't open, which [lists] leaves out; none where
  /// they can't be read.
  final Future<List<wire.Decision>> Function() past;

  /// Each chat, in the order of the list, but the one `opens` says you have
  /// open, ahead of all not read yet: it's asked before each round of them.
  /// One that can't be read, as its write was cut short, isn't among them.
  final Stream<ChatAsTold> Function({int? Function()? opens}) chats;
}

/// Where the phone keeps it: in [folder], which no backup of the phone holds,
/// a file for the lists, one for the decisions that aren't open and one for
/// each chat, each sealed ([Seal]).
///
/// Each names the pairing it came by and the [build] that wrote it. Another
/// pairing's is let go of. Another build's is told again without its marks,
/// so that the server sends each of its chats whole: this one may read what
/// it was sent otherwise.
final class PhoneCopy {
  PhoneCopy({required this.folder, required this.build, required this._keep});

  /// This phone's, for the app's [build], none for one of your own; null
  /// where it has no folder for it.
  static PhoneCopy? here({required String build, required TokenKeep keep}) =>
      switch (keptFileHere('chats')) {
        final file? => PhoneCopy(
          folder: Directory(file.path),
          build: build,
          keep: keep,
        ),
        null => null,
      };

  final Directory folder;
  final String build;
  final TokenKeep _keep;

  static const _lists = 'lists';
  static const _past = 'past';
  static String _nameOf(int chat) => 'chat-$chat';

  /// The files this Ruddr wrote, each whole.
  final _wrote = <String>{};

  /// What it writes, or lets go of, one after another.
  Future<void> _writing = Future.value();

  /// Once all it was given or let go of so far is so on the disk.
  Future<void> get written => _writing;

  /// What it holds of the pairing [token] names; null for nothing, and for
  /// what can't be read, which never keeps Ruddr from opening.
  Future<KeptCopy?> read(String token) async {
    try {
      if (!await File('${folder.path}/$_lists').exists()) return null;
      final key = await _keep.copyKey();
      final pairing = pairingNameOf(token);
      final lists = await _read(
        folder.path,
        key,
        _lists,
        pairing: pairing,
        of: (kept) =>
            ListsAsTold.fromJson(kept['lists']! as Map<String, Object?>),
      );
      if (lists == null) return null;
      return KeptCopy(
        lists,
        past: () => _pastOf(key, pairing),
        chats: ({opens}) => _chats(key, pairing, lists.order, opens: opens),
      );
    } on _Unreadable catch (unreadable) {
      // The rest is of no use without its lists. The key seals the pictures
      // too, and goes with its pairing alone.
      unreadable.pairingEnded ? forget() : _next(_empties);
      return null;
    } on Object {
      // A keychain or a disk that doesn't answer now.
      return null;
    }
  }

  /// How many chats are read at once: few enough that one you open meanwhile
  /// waits for a moment of them alone.
  static const _atOnce = 8;

  Stream<ChatAsTold> _chats(
    Uint8List key,
    String pairing,
    List<int> chats, {
    required int? Function()? opens,
  }) async* {
    final left = {...chats};
    while (left.isNotEmpty) {
      final opened = opens?.call();
      final round = left.contains(opened)
          ? [opened!]
          : left.take(_atOnce).toList();
      left.removeAll(round);
      final (:read, :unreadable) = await _readChats(
        folder.path,
        key,
        pairing: pairing,
        build: build,
        chats: round,
      );
      if (unreadable.isNotEmpty) _letsGo(unreadable);
      for (final (:chat, :mark, :events) in read) {
        yield ChatAsTold.of(chat, events, mark);
      }
    }
  }

  Future<List<wire.Decision>> _pastOf(Uint8List key, String pairing) async {
    try {
      return await _readPast(folder.path, key, pairing: pairing) ?? const [];
    } on _Unreadable {
      _letsGo([_past]);
      return const [];
    } on Object {
      return const [];
    }
  }

  /// Lets go of the files [names], which couldn't be read, so that no later
  /// start reads them again: but for one this Ruddr wrote since.
  void _letsGo(List<String> names) => _next(() async {
    for (final name in names) {
      final file = File('${folder.path}/$name');
      if (!_wrote.contains(name) && await file.exists()) await file.delete();
    }
  });

  /// Keeps [told] as it stands now: its lists, with the chats' rows [rows],
  /// where the server told any of them since they were last kept, and each
  /// chat it told anything of since.
  void keep(
    AsTold told, {
    required String token,
    Map<int, wire.ChatListRow>? rows,
  }) {
    final lists = told.listsMoved ? told.lists.copyWith(rows: rows) : null;
    final chats = [
      for (final chat in told.chats.values)
        if (chat.moved)
          (chat: chat, at: chat.told, mark: chat.mark, events: chat.events),
    ];
    if (lists == null && chats.isEmpty) return;
    final at = told.told;
    final pairing = pairingNameOf(token);
    _next(() async {
      final key = await _keep.copyKey();
      await _write(
        folder.path,
        key,
        pairing: pairing,
        build: build,
        lists: lists,
        order: told.lists.order,
        chats: [
          for (final (:chat, at: _, :mark, :events) in chats)
            (chat: chat.chat, mark: mark, events: events),
        ],
      );
      _wrote.addAll([
        if (lists != null) _lists,
        if (lists != null && !lists.openAlone) _past,
        for (final (:chat, at: _, mark: _, events: _) in chats)
          _nameOf(chat.chat),
      ]);
      if (lists != null) told.written(at);
      for (final (:chat, :at, mark: _, events: _) in chats) {
        chat.written(at);
      }
    });
  }

  /// Lets go of all of it, as the pairing it came by ends. Its folder stays,
  /// as an iPhone knows by the folder what its backups leave out.
  void forget() => _next(() async {
    await _keep.forgetCopyKey();
    await _empties();
  });

  Future<void> _empties() async {
    if (!await folder.exists()) return;
    await for (final each in folder.list()) {
      await each.delete(recursive: true);
    }
  }

  void _next(Future<void> Function() act) => _writing = _writing.then((
    _,
  ) async {
    try {
      await act();
    } on Object {
      // A disk that can't be written, or a keychain that doesn't open, keeps
      // none of it: the server has it all.
    }
  });

  /// What [of] makes of the file [name], as [pairing] kept it; null for no
  /// such file. One that no later start could read either throws
  /// [_Unreadable]; a disk that doesn't answer now, its own exception.
  static Future<T?> _read<T extends Object>(
    String folder,
    Uint8List key,
    String name, {
    required String pairing,
    required T Function(Map<String, Object?> kept) of,
  }) async {
    final Uint8List sealed;
    try {
      sealed = await File('$folder/$name').readAsBytes();
    } on PathNotFoundException {
      return null;
    }
    final packed = await Seal(key).opens(sealed, name: name);
    if (packed == null) throw const _Unreadable();
    try {
      final kept =
          jsonDecode(utf8.decode(gzip.decode(packed))) as Map<String, Object?>;
      if (kept['pairing'] != pairing) {
        throw const _Unreadable(pairingEnded: true);
      }
      return of(kept);
    } on _Unreadable {
      rethrow;
    } on Object {
      // Another build's, which this one can't read.
      throw const _Unreadable();
    }
  }

  /// Off the interface's isolate, as each chat is some work to read: those it
  /// could, and the names of the files it couldn't.
  static Future<({List<_KeptChat> read, List<String> unreadable})> _readChats(
    String folder,
    Uint8List key, {
    required String pairing,
    required String build,
    required List<int> chats,
  }) => Isolate.run(() async {
    final read = <_KeptChat>[];
    final unreadable = <String>[];
    for (final chat in chats) {
      final name = _nameOf(chat);
      try {
        final kept = await _read<_KeptChat>(
          folder,
          key,
          name,
          pairing: pairing,
          of: (kept) => (
            chat: chat,
            // A build of your own changes with no name of its own.
            mark: build.isNotEmpty && kept['build'] == build
                ? kept['mark'] as String?
                : null,
            events: [
              for (final event in kept['events']! as List<Object?>)
                wire.ChatModelEvent.fromJson(event! as Map<String, dynamic>),
            ],
          ),
        );
        if (kept != null) read.add(kept);
      } on _Unreadable {
        unreadable.add(name);
      } on FileSystemException {
        // The server brings it.
      }
    }
    return (read: read, unreadable: unreadable);
  });

  static Future<List<wire.Decision>?> _readPast(
    String folder,
    Uint8List key, {
    required String pairing,
  }) => Isolate.run(
    () => _read(
      folder,
      key,
      _past,
      pairing: pairing,
      of: (kept) => [
        for (final decision in kept['decisions']! as List<Object?>)
          wire.Decision.fromJson(decision! as Map<String, dynamic>),
      ],
    ),
  );

  /// Off the interface's isolate too, each file whole or not at all, and
  /// those of the chats the [order] has no more let go of.
  static Future<void> _write(
    String folder,
    Uint8List key, {
    required String pairing,
    required String build,
    required ListsAsTold? lists,
    required List<int> order,
    required List<_KeptChat> chats,
  }) => Isolate.run(() async {
    final seal = Seal(key);
    await Directory(folder).create(recursive: true);
    Future<void> writes(String name, Map<String, Object?> kept) async {
      final packed = _gzip.encode(
        utf8.encode(jsonEncode({'pairing': pairing, 'build': build, ...kept})),
      );
      final next = File('$folder/$name.new');
      await next.writeAsBytes(await seal.seals(packed, name: name));
      await next.rename('$folder/$name');
    }

    for (final (:chat, :mark, :events) in chats) {
      await writes(_nameOf(chat), {
        'mark': mark,
        'events': [for (final event in events) event.toJson()],
      });
    }
    if (lists == null) return;
    if (!lists.openAlone) {
      await writes(_past, {
        'decisions': [
          for (final decision in [...?lists.decisions?.values])
            if (!isOpen(decision)) decision.toJson(),
        ],
      });
    }
    await writes(_lists, {'lists': lists.toJson()});
    final listed = {_lists, _past, for (final chat in order) _nameOf(chat)};
    await for (final each in Directory(folder).list()) {
      final name = each.uri.pathSegments.last;
      if (each is File && !listed.contains(name)) await each.delete();
    }
  });

  static final _gzip = GZipCodec(level: 4);
}

/// A chat as its file holds it.
typedef _KeptChat = ({
  int chat,
  String? mark,
  List<wire.ChatModelEvent> events,
});

/// What a file of the copy throws that no later start could read either: cut
/// short, sealed under another key, written by another build so that this one
/// can't read it, or by another pairing, as [pairingEnded] says.
final class _Unreadable implements Exception {
  const _Unreadable({this.pairingEnded = false});

  final bool pairingEnded;
}
