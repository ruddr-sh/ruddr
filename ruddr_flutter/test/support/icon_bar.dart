import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Linux desktop's bar as an app's icon meets it over D-Bus, on a session
/// bus of the test's own (linux_clock_icon.dart): the watcher each icon is
/// registered with, by KDE's name for it, and the bar itself, which asks each
/// for its menu and tells it your clicks, as KDE's and Ubuntu's do.
class IconBar {
  IconBar._(this._address);

  final DBusAddress _address;
  final _clients = <DBusClient>[];

  /// The watcher, while the desktop has one.
  _Watcher? _watcher;

  /// The tokens the app's window was given, in order, by the runner's channel.
  final tokens = <Object?>[];

  /// Starts a session, whose desktop shows icons in its bar when [shows].
  static Future<IconBar> start({required bool shows}) async {
    final server = DBusServer();
    final address = await server.listenAddress(
      DBusAddress.unix(dir: Directory.systemTemp),
    );
    final bar = IconBar._(address);
    if (shows) await bar.comes();
    const runner = MethodChannel('ruddr/notifications');
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(runner, (call) async {
      if (call.method == 'token') bar.tokens.add(call.arguments);
      return null;
    });
    addTearDown(() async {
      messenger.setMockMethodCallHandler(runner, null);
      for (final client in bar._clients) {
        await client.close();
      }
      await server.close();
    });
    return bar;
  }

  /// A connection to the session's bus, as an app opens one.
  DBusClient session() {
    final client = DBusClient(_address);
    _clients.add(client);
    return client;
  }

  /// The desktop shows icons from now on, as its screen unlocks or as you turn
  /// its extension on; or, while it does, by a program that takes the last
  /// one's place at once, with none of its icons.
  Future<void> comes() async {
    final client = session();
    final watcher = _watcher = _Watcher(() => _registered.add(null));
    await client.registerObject(watcher);
    await client.requestName(
      _Watcher.name,
      flags: {
        DBusRequestNameFlag.allowReplacement,
        DBusRequestNameFlag.replaceExisting,
      },
    );
  }

  /// It shows none from now on, and forgets those it had.
  Future<void> goes() async {
    final client = _watcher!.client!;
    _watcher = null;
    await client.close();
  }

  /// Once an icon is next registered with it, or with the one that comes in its
  /// place.
  Future<void> get registers => _registered.stream.first;
  final _registered = StreamController<void>.broadcast();

  /// The icons it shows, each by its app's name on the bus, once those whose
  /// connection ended are gone.
  Future<List<String>> icons() async {
    final watcher = _watcher;
    if (watcher == null) return const [];
    return [
      for (final name in watcher.registered)
        if (await watcher.client!.nameHasOwner(name)) name,
    ];
  }

  DBusRemoteObject _item(String name) => DBusRemoteObject(
    _watcher!.client!,
    name: name,
    path: DBusObjectPath('/StatusNotifierItem'),
  );

  Future<DBusRemoteObject> _menuOf(String name) async {
    final path = await _item(name).getProperty(_itemInterface, 'Menu');
    return DBusRemoteObject(
      _watcher!.client!,
      name: name,
      path: path.asObjectPath(),
    );
  }

  static const _itemInterface = 'org.kde.StatusNotifierItem';
  static const _menuInterface = 'com.canonical.dbusmenu';

  /// The rows of the one icon's menu, by their ids, each its words, or `-` for
  /// a line.
  Future<Map<int, String>> _rows() async {
    final menu = await _menuOf((await icons()).single);
    final laidOut = await menu.callMethod(_menuInterface, 'GetLayout', [
      const DBusInt32(0),
      const DBusInt32(-1),
      DBusArray.string(const []),
    ], replySignature: DBusSignature('u(ia{sv}av)'));
    final [_, _, rows] = laidOut.returnValues[1].asStruct();
    return {
      for (final row in rows.asVariantArray())
        if (row.asStruct() case [final id, final properties, _])
          id.asInt32(): switch (properties.asStringVariantDict()) {
            {'type': DBusString(value: 'separator')} => '-',
            {'label': DBusString(value: final label)} => label,
            final other => throw StateError('a row of $other'),
          },
    };
  }

  /// What the one icon's menu reads, row by row, `-` for a line.
  Future<List<String>> menu() async => [...(await _rows()).values];

  /// What the one icon is called.
  Future<String> title() async {
    final item = _item((await icons()).single);
    return (await item.getProperty(_itemInterface, 'Title')).asString();
  }

  /// Clicks the one icon, handing its app [token] for its window first.
  Future<void> click({required String token}) async {
    final item = _item((await icons()).single);
    await item.callMethod(_itemInterface, 'ProvideXdgActivationToken', [
      DBusString(token),
    ]);
    await item.callMethod(_itemInterface, 'Activate', const [
      DBusInt32(0),
      DBusInt32(0),
    ]);
  }

  /// Picks the row that reads [words] in the one icon's menu.
  Future<void> pick(String words) async {
    final row = (await _rows()).entries.singleWhere(
      (row) => row.value == words,
    );
    final menu = await _menuOf((await icons()).single);
    await menu.callMethod(_menuInterface, 'Event', [
      DBusInt32(row.key),
      const DBusString('clicked'),
      const DBusVariant(DBusInt32(0)),
      const DBusUint32(0),
    ]);
  }
}

/// The program that keeps a session's icons, whose bar shows them.
class _Watcher extends DBusObject {
  _Watcher(this._told) : super(DBusObjectPath('/StatusNotifierWatcher'));

  /// Told of each icon registered.
  final void Function() _told;

  static const name = 'org.kde.StatusNotifierWatcher';

  final registered = <String>[];

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    switch ((call.name, call.values)) {
      case ('RegisterStatusNotifierItem', [DBusString(value: final item)]):
        registered.add(item);
        _told();
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async =>
      name == 'IsStatusNotifierHostRegistered'
      ? DBusGetPropertyResponse(const DBusBoolean(true))
      : DBusMethodErrorResponse.unknownProperty();
}
