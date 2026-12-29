import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Linux desktop's Secret Service on a session bus of the test's own
/// (https://specifications.freedesktop.org/secret-service/latest/), as an app
/// meets it (A542): one default keyring, there or not, which may be locked,
/// with the items in it. What asks you for its password waits for the test,
/// which answers it ([answers]) or cancels it ([cancels]).
final class SecretService {
  SecretService._(this._address);

  final DBusAddress _address;
  final _clients = <DBusClient>[];
  DBusClient? _serves;

  static const _name = 'org.freedesktop.secrets';
  static const _collection = '/org/freedesktop/secrets/collection/login';

  /// Whether there's a default keyring, and whether it's locked.
  var _there = false;
  var _locked = false;

  /// What each item keeps and is found by, in the order they were made.
  final _items = <({Map<String, String> found, List<int> kept})>[];

  /// The questions asked, in order, each done as it's answered.
  final _questions = <({DBusObjectPath path, void Function() opens})>[];

  /// How many of its questions stand, or stood, before you: each once the app
  /// has it shown.
  var asked = 0;

  /// Whether it turns a question down by itself the moment it's shown, as
  /// GNOME does once you cancelled it a few times.
  var turnsDown = false;

  /// What the app's item keeps, as the plugin before it wrote it.
  Map<String, Object?> get kept =>
      jsonDecode(utf8.decode(_items.single.kept)) as Map<String, Object?>;

  /// A bus with no Secret Service on it.
  static Future<SecretService> none() async {
    final server = DBusServer();
    final service = SecretService._(
      await server.listenAddress(DBusAddress.unix(dir: Directory.systemTemp)),
    );
    addTearDown(() async {
      for (final client in service._clients) {
        await client.close();
      }
      await server.close();
    });
    return service;
  }

  /// A Secret Service with a default keyring, [locked] or open, which holds
  /// [entries] as the app keeps them; with none of them where they're null,
  /// and with no keyring at all where [keyring] says there's none.
  static Future<SecretService> start({
    required bool locked,
    required Map<String, String>? entries,
    bool keyring = true,
  }) async {
    final service = await none();
    service
      .._there = keyring
      .._locked = locked;
    if (entries != null) {
      service._items.add((
        found: {'account': 'sh.ruddr.app.secureStorage', 'xdg:schema': 'old'},
        kept: utf8.encode(jsonEncode(entries)),
      ));
    }
    final serves = service._serves = service.session();
    await serves.registerObject(_Root(service));
    await serves.registerObject(_Collection(service));
    for (var at = 0; at < service._items.length; at++) {
      await serves.registerObject(_Item(service, at));
    }
    await serves.requestName(_name);
    return service;
  }

  /// A connection to its bus, as an app opens one.
  DBusClient session() => _kept(DBusClient(_address));

  /// [session], on a bus that takes its time to say whose a name is, so that
  /// whatever the app doesn't wait for comes before it.
  DBusClient sessionSlowToName() => _kept(_SlowToName(_address));

  DBusClient _kept(DBusClient client) {
    _clients.add(client);
    return client;
  }

  /// You give the password the last question asks for.
  Future<void> answers() async {
    final question = _questions.last;
    question.opens();
    await _completes(question.path, dismissed: false);
  }

  /// You cancel the last question.
  Future<void> cancels() => _completes(_questions.last.path, dismissed: true);

  Future<void> _completes(DBusObjectPath path, {required bool dismissed}) =>
      _serves!.emitSignal(
        path: path,
        interface: 'org.freedesktop.Secret.Prompt',
        name: 'Completed',
        values: [
          DBusBoolean(dismissed),
          DBusVariant(DBusObjectPath(_collection)),
        ],
      );

  /// It goes, as one that crashed, whatever it asked.
  Future<void> goes() async {
    final serves = _serves!;
    _serves = null;
    _clients.remove(serves);
    await serves.close();
  }

  Future<DBusObjectPath> _asks(void Function() opens) async {
    final path = DBusObjectPath(
      '/org/freedesktop/secrets/prompt/p${_questions.length}',
    );
    _questions.add((path: path, opens: opens));
    await _serves!.registerObject(_Prompt(this, path));
    return path;
  }
}

final _none = DBusObjectPath('/');

class _Root extends DBusObject {
  _Root(this._of) : super(DBusObjectPath('/org/freedesktop/secrets'));

  final SecretService _of;

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    switch ((call.name, call.values)) {
      case ('OpenSession', [DBusString(value: 'plain'), _]):
        return DBusMethodSuccessResponse([
          const DBusVariant(DBusString('')),
          DBusObjectPath('/org/freedesktop/secrets/session/s1'),
        ]);
      case ('SearchItems', [final DBusDict attributes]):
        final asked = {
          for (final MapEntry(:key, :value) in attributes.children.entries)
            key.asString(): value.asString(),
        };
        final found = [
          for (final (at, item) in _of._items.indexed)
            if (asked.entries.every((it) => item.found[it.key] == it.value))
              DBusObjectPath('${SecretService._collection}/$at'),
        ];
        return DBusMethodSuccessResponse([
          DBusArray.objectPath(_of._locked ? [] : found),
          DBusArray.objectPath(_of._locked ? found : []),
        ]);
      case ('Unlock', [final paths]):
        if (!_of._locked) return DBusMethodSuccessResponse([paths, _none]);
        return DBusMethodSuccessResponse([
          DBusArray.objectPath(const []),
          await _of._asks(() => _of._locked = false),
        ]);
      case ('ReadAlias', [DBusString(value: 'default')]):
        return DBusMethodSuccessResponse([
          _of._there ? DBusObjectPath(SecretService._collection) : _none,
        ]);
      case ('CreateCollection', [_, DBusString(value: 'default')]):
        return DBusMethodSuccessResponse([
          _none,
          await _of._asks(() => _of._there = true),
        ]);
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

class _Collection extends DBusObject {
  _Collection(this._of) : super(DBusObjectPath(SecretService._collection));

  final SecretService _of;

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (_of._locked || !_of._there) return _isLocked;
    switch ((call.name, call.values)) {
      case (
        'CreateItem',
        [final properties, DBusStruct(:final children), DBusBoolean()],
      ):
        final found = properties
            .asStringVariantDict()['org.freedesktop.Secret.Item.Attributes']!;
        _of._items.add((
          found: {
            for (final MapEntry(:key, :value) in found.asDict().entries)
              key.asString(): value.asString(),
          },
          kept: children[2].asByteArray().toList(),
        ));
        final item = _Item(_of, _of._items.length - 1);
        await _of._serves!.registerObject(item);
        return DBusMethodSuccessResponse([item.path, _none]);
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

class _Item extends DBusObject {
  _Item(this._of, this._at)
    : super(DBusObjectPath('${SecretService._collection}/$_at'));

  final SecretService _of;
  final int _at;

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (_of._locked) return _isLocked;
    switch ((call.name, call.values)) {
      case ('GetSecret', [final session]):
        return DBusMethodSuccessResponse([
          DBusStruct([
            session,
            DBusArray.byte(const []),
            DBusArray.byte(_of._items[_at].kept),
            const DBusString('text/plain'),
          ]),
        ]);
      case ('SetSecret', [DBusStruct(:final children)]):
        _of._items[_at] = (
          found: _of._items[_at].found,
          kept: children[2].asByteArray().toList(),
        );
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

class _Prompt extends DBusObject {
  _Prompt(this._of, super.path);

  final SecretService _of;

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.name != 'Prompt') return DBusMethodErrorResponse.unknownMethod();
    _of.asked++;
    if (_of.turnsDown) await _of.cancels();
    return DBusMethodSuccessResponse();
  }
}

class _SlowToName extends DBusClient {
  _SlowToName(super.address);

  @override
  Future<String?> getNameOwner(String name) async {
    final owner = await super.getNameOwner(name);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return owner;
  }
}

final _isLocked = DBusMethodErrorResponse(
  'org.freedesktop.Secret.Error.IsLocked',
);
