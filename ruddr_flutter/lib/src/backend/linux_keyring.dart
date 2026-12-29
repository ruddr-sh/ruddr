import 'dart:async';
import 'dart:convert';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'
    show IOSOptions;

import 'token_keep.dart';

/// Why a Linux desktop's keyring gave nothing: there's none, it didn't
/// answer as one does, or it's locked and you cancelled its question.
final class KeyringClosed implements Exception {
  const KeyringClosed(this.why);

  final String why;

  @override
  String toString() => 'The keyring gave nothing: $why';
}

/// The entries of a Linux desktop's keyring, asked of its Secret Service over
/// D-Bus (https://specifications.freedesktop.org/secret-service/latest/),
/// which GNOME's keyring, KDE's wallet and others serve (A542).
///
/// flutter_secure_storage asks it on the app's main thread, where a locked
/// keyring's question holds the whole window, its first frame too, until you
/// answer it. Here each ask waits as any call does, and [asks] says while the
/// question stands. The entries stand where the plugin kept them, one text of
/// them all in one item, which it finds by the same attribute, so what it kept
/// is read.
final class LinuxKeyring implements KeptEntries {
  LinuxKeyring({this._session = DBusClient.session});

  final DBusClient Function() _session;

  static const _name = 'org.freedesktop.secrets';
  static final _root = DBusObjectPath('/org/freedesktop/secrets');
  static final _none = DBusObjectPath('/');
  static const _service = 'org.freedesktop.Secret.Service';
  static const _collection = 'org.freedesktop.Secret.Collection';
  static const _item = 'org.freedesktop.Secret.Item';
  static const _prompt = 'org.freedesktop.Secret.Prompt';

  /// What its item is found by, and what it's made with: the plugin's own.
  static const _found = {'account': 'sh.ruddr.app.secureStorage'};
  static const _made = {
    ..._found,
    'xdg:schema': 'sh.ruddr.app/FlutterSecureStorage',
  };

  /// Its connection to the session's bus, and its session with the service,
  /// as the first ask opens them; opened anew by the next where that failed.
  Future<({DBusClient client, DBusObjectPath session})>? _opened;

  /// The asks, one at a time: each of them reads or writes the one item.
  var _last = Future<void>.value();

  @override
  ValueListenable<bool> get asks => _asks;
  final _asks = ValueNotifier(false);

  @override
  Future<String?> read({required String key, IOSOptions? iOptions}) =>
      _inTurn(() async => (await _entries()).entries[key]);

  @override
  Future<void> write({
    required String key,
    required String value,
    IOSOptions? iOptions,
  }) => _inTurn(() async {
    final (:item, :entries) = await _entries();
    entries[key] = value;
    await _keep(item, entries);
  });

  @override
  Future<void> delete({required String key}) => _inTurn(() async {
    final (:item, :entries) = await _entries();
    if (entries.remove(key) != null) await _keep(item, entries);
  });

  /// Does [ask] once those before it are done.
  ///
  /// Throws [KeyringClosed] for whatever fails on the way to the keyring.
  Future<T> _inTurn<T>(Future<T> Function() ask) {
    final done = _last.then((_) async {
      try {
        return await ask();
      } on KeyringClosed {
        rethrow;
      } catch (error) {
        throw KeyringClosed('$error');
      }
    });
    _last = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  Future<({DBusClient client, DBusObjectPath session})> _open() {
    if (_opened case final opened?) return opened;
    final opening = _opened = () async {
      final client = _session();
      try {
        // In the clear over your own session's bus, which its daemon and the
        // two ends of it read alone.
        final [_, session] = await _call(
          client,
          _root,
          _service,
          'OpenSession',
          [const DBusString('plain'), const DBusVariant(DBusString(''))],
        );
        return (client: client, session: session.asObjectPath());
      } catch (_) {
        unawaited(client.close().catchError((Object _) {}));
        rethrow;
      }
    }();
    opening.then<void>((_) {}, onError: (Object _) => _opened = null);
    return opening;
  }

  static Future<List<DBusValue>> _call(
    DBusClient client,
    DBusObjectPath path,
    String interface,
    String method,
    List<DBusValue> values,
  ) async => (await client.callMethod(
    destination: _name,
    path: path,
    interface: interface,
    name: method,
    values: values,
  )).returnValues;

  /// The app's item, open, and what it holds; none before one is made, which
  /// asks nothing, however locked the keyring is.
  Future<({DBusObjectPath? item, Map<String, String> entries})>
  _entries() async {
    final (:client, :session) = await _open();
    final [open, locked] = await _call(client, _root, _service, 'SearchItems', [
      _attributes(_found),
    ]);
    final DBusObjectPath item;
    if (open.asObjectPathArray().firstOrNull case final found?) {
      item = found;
    } else if (locked.asObjectPathArray().firstOrNull case final found?) {
      await _unlock(client, item = found);
    } else {
      return (item: null, entries: <String, String>{});
    }
    final [secret] = await _call(client, item, _item, 'GetSecret', [session]);
    final kept = secret.asStruct()[2].asByteArray().toList();
    return (item: item, entries: _entriesIn(kept));
  }

  static Map<String, String> _entriesIn(List<int> kept) {
    try {
      return {
        for (final MapEntry(:key, :value)
            in (jsonDecode(utf8.decode(kept)) as Map<String, Object?>).entries)
          if (value is String) key: value,
      };
    } on Object {
      // Not what the app keeps: it holds nothing of its own.
      return {};
    }
  }

  /// Keeps [entries] in [item], or in one it makes in your default keyring,
  /// that one opened, or made, first.
  Future<void> _keep(DBusObjectPath? item, Map<String, String> entries) async {
    final (:client, :session) = await _open();
    final secret = DBusStruct([
      session,
      DBusArray.byte(const []),
      DBusArray.byte(utf8.encode(jsonEncode(entries))),
      const DBusString('text/plain'),
    ]);
    if (item != null) {
      await _call(client, item, _item, 'SetSecret', [secret]);
      return;
    }
    final [alias] = await _call(client, _root, _service, 'ReadAlias', [
      const DBusString('default'),
    ]);
    var keyring = alias.asObjectPath();
    if (keyring == _none) {
      final [made, prompt] = await _call(
        client,
        _root,
        _service,
        'CreateCollection',
        [
          DBusDict.stringVariant(const {
            '$_collection.Label': DBusString('Default keyring'),
          }),
          const DBusString('default'),
        ],
      );
      keyring = made.asObjectPath();
      if (prompt.asObjectPath() case final prompt when prompt != _none) {
        keyring = (await _answered(client, prompt)).asObjectPath();
      }
    } else {
      await _unlock(client, keyring);
    }
    final [_, prompt] = await _call(
      client,
      keyring,
      _collection,
      'CreateItem',
      [
        DBusDict.stringVariant({
          '$_item.Label': const DBusString('Ruddr'),
          '$_item.Attributes': _attributes(_made),
        }),
        secret,
        const DBusBoolean(true),
      ],
    );
    if (prompt.asObjectPath() case final prompt when prompt != _none) {
      await _answered(client, prompt);
    }
  }

  /// Opens the keyring [path] is in, or is, by its question where it's
  /// locked.
  Future<void> _unlock(DBusClient client, DBusObjectPath path) async {
    final [open, prompt] = await _call(client, _root, _service, 'Unlock', [
      DBusArray.objectPath([path]),
    ]);
    if (prompt.asObjectPath() case final prompt when prompt != _none) {
      await _answered(client, prompt);
    } else if (!open.asObjectPathArray().contains(path)) {
      throw const KeyringClosed('it stayed locked');
    }
  }

  /// What [prompt], a question of the keyring's own, gives once you answered
  /// it, however long you take.
  ///
  /// Throws [KeyringClosed] when you cancelled it, or its service went.
  Future<DBusValue> _answered(DBusClient client, DBusObjectPath prompt) async {
    // Who answers is known before it's asked. Named by the service, the
    // answer is dropped until the bus has said whose name that is, so one
    // that comes at once, as from a keyring that turns its question down by
    // itself, would be missed, and waited for for good.
    final owner = await client.getNameOwner(_name);
    if (owner == null) throw const KeyringClosed('it went');
    final answered = Completer<DBusValue>();
    // It may fail before it's awaited, as the question is still asked for.
    answered.future.ignore();
    void fails(String why) {
      if (!answered.isCompleted) answered.completeError(KeyringClosed(why));
    }

    final heard = [
      DBusSignalStream(
        client,
        sender: owner,
        interface: _prompt,
        name: 'Completed',
        path: prompt,
      ).listen((signal) {
        final [dismissed, result] = signal.values;
        if (dismissed.asBoolean()) return fails('you cancelled its question');
        if (!answered.isCompleted) answered.complete(result.asVariant());
      }, onError: (Object error) => fails('$error')),
      client.nameOwnerChanged.listen((change) {
        if (change.name == _name && change.newOwner == null) fails('it went');
      }, onError: (Object error) => fails('$error')),
    ];
    _asks.value = true;
    try {
      // Shown over no window of ours, as the desktop shows its own.
      await _call(client, prompt, _prompt, 'Prompt', [const DBusString('')]);
      return await answered.future;
    } finally {
      _asks.value = false;
      for (final each in heard) {
        unawaited(each.cancel());
      }
    }
  }

  static DBusDict _attributes(Map<String, String> attributes) =>
      DBusDict(DBusSignature('s'), DBusSignature('s'), {
        for (final MapEntry(:key, :value) in attributes.entries)
          DBusString(key): DBusString(value),
      });
}
