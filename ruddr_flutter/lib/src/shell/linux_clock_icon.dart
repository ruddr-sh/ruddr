import 'dart:async';
import 'dart:io' show File, pid;
import 'dart:ui' as ui;

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';

import '../app.dart' show appName;
import 'clock_icon.dart';
import 'linux_notifications.dart' show giveWindowToken;

/// The icon as a desktop draws it: [side] pixels square, each in four bytes,
/// alpha, red, green and blue.
typedef IconPicture = ({int side, Uint8List argb});

/// The app's icon in [file], as release.sh puts it beside the executable, at
/// each size a desktop's bar draws one, on a screen at any scale; none where
/// it isn't there, as in a build of your own.
Future<List<IconPicture>> iconPicturesOf(File file) async {
  if (!await file.exists()) return const [];
  final bytes = await file.readAsBytes();
  return [
    for (final side in const [22, 24, 32, 48, 64])
      await _pictureOf(bytes, side: side),
  ];
}

Future<IconPicture> _pictureOf(Uint8List bytes, {required int side}) async {
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: side,
    targetHeight: side,
  );
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  final rgba = (await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  ))!;
  image.dispose();
  final argb = Uint8List(rgba.lengthInBytes);
  for (var at = 0; at < argb.length; at += 4) {
    argb[at] = rgba.getUint8(at + 3);
    argb[at + 1] = rgba.getUint8(at);
    argb[at + 2] = rgba.getUint8(at + 1);
    argb[at + 3] = rgba.getUint8(at + 2);
  }
  return (side: side, argb: argb);
}

/// Linux's icon by the clock (platform.md, *With its window closed*), over
/// D-Bus, as KDE, Ubuntu's GNOME, Xfce, Cinnamon and others show one
/// (https://www.freedesktop.org/wiki/Specifications/StatusNotifierItem/). Each
/// of those has one program that keeps the session's icons, the watcher. A
/// desktop with none, as Fedora's GNOME, shows none, and closing the window
/// there ends Ruddr.
///
/// xdg_status_notifier_item, the package for it, couldn't serve: it answers by
/// the name the specification proposes, `org.freedesktop.StatusNotifierItem`,
/// where every desktop asks by KDE's; it hands on no token, without which the
/// window stays behind on Wayland; and it stands on a D-Bus package older than
/// Ruddr's.
final class LinuxClockIcon implements ClockIcon {
  LinuxClockIcon({
    this._session = DBusClient.session,
    Future<List<IconPicture>> Function()? pictures,
  }) : _pictures = pictures ?? (() async => const []) {
    _said = _follow();
  }

  final DBusClient Function() _session;

  /// Reads the icon, at each size it's kept in.
  final Future<List<IconPicture>> Function() _pictures;

  /// Once the desktop has said whether it shows icons, which a Ruddr started
  /// with its window closed waits for.
  late final Future<void> _said;

  static const _watcher = 'org.kde.StatusNotifierWatcher';
  static final _watcherPath = DBusObjectPath('/StatusNotifierWatcher');

  /// What the desktop is asked and heard over, as long as Ruddr runs; null on
  /// a session with no bus.
  DBusClient? _bus;

  @override
  ValueListenable<bool> get shows => _shows;
  final _shows = ValueNotifier(false);

  final _picked = StreamController<ClockPick>.broadcast();

  @override
  Stream<ClockPick> get picked => _picked.stream;

  Future<void> _follow() async {
    try {
      final bus = _session();
      // Heard before the first look, so that nothing comes between them. A
      // desktop that starts again, or whose screen locks, takes its watcher
      // away and brings it back.
      bus.nameOwnerChanged.where((event) => event.name == _watcher).listen((_) {
        _anew = true;
        _lookAgain();
      });
      DBusSignalStream(bus, interface: _watcher).listen((signal) {
        if (signal.name.startsWith('StatusNotifierHost')) _lookAgain();
      });
      _bus = bus;
      _lookAgain();
      await _looking;
    } catch (error) {
      debugPrint('This desktop says of no icons by its clock: $error');
    }
  }

  Future<void> _looking = Future.value();

  void _lookAgain() => _looking = _looking.then((_) => _look());

  /// Whether the watcher has come anew since it was last looked for, with none
  /// of the icons it had, however quickly it was back.
  var _anew = false;

  /// Whether the desktop shows icons now. One that does again has Ruddr's put
  /// back first, while it's out.
  Future<void> _look() async {
    final anew = _anew;
    _anew = false;
    final shows = await _hasHost();
    if (shows && (anew || !_shows.value)) await _out?.register(_bus!);
    _shows.value = shows;
  }

  Future<bool> _hasHost() async {
    try {
      final bus = _bus!;
      if (!await bus.nameHasOwner(_watcher)) return false;
      final host = await DBusRemoteObject(
        bus,
        name: _watcher,
        path: _watcherPath,
      ).getProperty(_watcher, 'IsStatusNotifierHostRegistered');
      return host.asBoolean();
    } catch (_) {
      return false;
    }
  }

  /// The icon while it's there.
  _Item? _out;

  /// What was asked of the icon last, which the next waits for.
  Future<void> _asked = Future.value();

  Future<T> _inTurn<T>(Future<T> Function() ask) {
    final asked = _asked.then((_) => ask());
    _asked = asked.then((_) {}, onError: (Object _) {});
    return asked;
  }

  @override
  Future<bool> put({required String pause}) => _inTurn(() async {
    await _said;
    if (_out case final out?) {
      await out.menu.read(pause);
      return true;
    }
    final bus = _bus;
    if (bus == null || !_shows.value) return false;
    final item = _Item(
      // On a connection of its own, which ends with it: some desktops keep an
      // icon for as long as its connection stands.
      _session(),
      pictures: await _pictures().catchError((Object _) => <IconPicture>[]),
      pause: pause,
      picked: _picked.add,
    );
    if (!await item.register(bus)) {
      await item.close();
      return false;
    }
    _out = item;
    return true;
  });

  @override
  Future<void> take() => _inTurn(() async {
    final out = _out;
    _out = null;
    await out?.close();
  });
}

/// The icon as the desktop asks it, by KDE's name for one.
class _Item extends DBusObject {
  _Item(
    this._own, {
    required this.pictures,
    required String pause,
    required this.picked,
  }) : menu = _Menu(pause: pause, picked: picked),
       super(DBusObjectPath('/StatusNotifierItem'));

  static const _interface = 'org.kde.StatusNotifierItem';

  final DBusClient _own;
  final List<IconPicture> pictures;
  final void Function(ClockPick) picked;
  final _Menu menu;

  static final _name = '$_interface-$pid-1';

  var _exported = false;

  /// Has the desktop show it, through the watcher on [bus]: whether it took
  /// it.
  Future<bool> register(DBusClient bus) async {
    try {
      if (!_exported) {
        await _own.registerObject(menu);
        await _own.registerObject(this);
        await _own.requestName(_name);
        _exported = true;
      }
      await bus.callMethod(
        destination: LinuxClockIcon._watcher,
        path: LinuxClockIcon._watcherPath,
        interface: LinuxClockIcon._watcher,
        name: 'RegisterStatusNotifierItem',
        values: [DBusString(_name)],
      );
      return true;
    } catch (error) {
      debugPrint("This desktop took no icon by its clock: $error");
      return false;
    }
  }

  /// Takes it out of the bar: gone once this is over, by its name, which the
  /// desktop hears go.
  Future<void> close() async {
    try {
      try {
        await _own.releaseName(_name);
      } finally {
        await _own.close();
      }
    } catch (_) {
      // The desktop went first.
    }
  }

  late final Map<String, DBusValue> _properties = {
    'Category': const DBusString('Communications'),
    'Id': const DBusString('ruddr'),
    'Title': const DBusString(appName),
    'Status': const DBusString('Active'),
    'WindowId': const DBusInt32(0),
    'IconName': const DBusString(''),
    'IconPixmap': DBusArray(DBusSignature('(iiay)'), [
      for (final (:side, :argb) in pictures)
        DBusStruct([DBusInt32(side), DBusInt32(side), DBusArray.byte(argb)]),
    ]),
    'ToolTip': DBusStruct([
      const DBusString(''),
      DBusArray(DBusSignature('(iiay)'), []),
      const DBusString(appName),
      const DBusString(''),
    ]),
    // A click opens Ruddr where the desktop leaves it to the icon, as KDE
    // does; Ubuntu's opens the menu, and a double click opens Ruddr.
    'ItemIsMenu': const DBusBoolean(false),
    'Menu': menu.path,
  };

  // Some desktops read from it whether a click can open Ruddr.
  @override
  List<DBusIntrospectInterface> introspect() {
    DBusIntrospectMethod method(String name, List<String> takes) =>
        DBusIntrospectMethod(
          name,
          args: [
            for (final type in takes)
              DBusIntrospectArgument(
                DBusSignature(type),
                DBusArgumentDirection.in_,
              ),
          ],
        );
    return [
      DBusIntrospectInterface(
        _interface,
        methods: [
          method('Activate', ['i', 'i']),
          method('SecondaryActivate', ['i', 'i']),
          method('ContextMenu', ['i', 'i']),
          method('Scroll', ['i', 's']),
          method('ProvideXdgActivationToken', ['s']),
        ],
        properties: [
          for (final MapEntry(key: name, :value) in _properties.entries)
            DBusIntrospectProperty(
              name,
              value.signature,
              access: DBusPropertyAccess.read,
            ),
        ],
      ),
    ];
  }

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != _interface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch ((call.name, call.values)) {
      case ('ProvideXdgActivationToken', [DBusString(value: final token)]):
        await giveWindowToken(token);
      case ('Activate' || 'SecondaryActivate', _):
        picked(ClockPick.open);
      // The desktop draws the menu itself, and a wheel does nothing.
      case ('ContextMenu' || 'Scroll', _):
        break;
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
    return DBusMethodSuccessResponse();
  }

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async =>
      switch (_properties[name]) {
        final value? when interface == _interface => DBusGetPropertyResponse(
          value,
        ),
        _ => DBusMethodErrorResponse.unknownProperty(),
      };

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async =>
      DBusGetAllPropertiesResponse(
        interface == _interface ? _properties : const {},
      );
}

/// The icon's menu as the desktop reads it, by Canonical's protocol for one
/// over D-Bus (`com.canonical.dbusmenu`), and draws it itself.
class _Menu extends DBusObject {
  _Menu({required this._pause, required this.picked})
    : super(DBusObjectPath('/StatusNotifierMenu'));

  static const _interface = 'com.canonical.dbusmenu';

  String _pause;
  final void Function(ClockPick) picked;

  /// The menu itself, which its rows stand in.
  static const _root = 0;

  /// Its rows by their ids, each a pick, or null for a line.
  static const _rows = <int, ClockPick?>{
    1: ClockPick.open,
    2: null,
    3: ClockPick.pause,
    4: null,
    5: ClockPick.quit,
  };

  Map<String, DBusValue> _propertiesOf(int id) => switch (_rows[id]) {
    _ when id == _root => const {'children-display': DBusString('submenu')},
    ClockPick.open => const {'label': DBusString(ClockIcon.open)},
    ClockPick.pause => {'label': DBusString(_pause)},
    ClockPick.quit => const {'label': DBusString(ClockIcon.quit)},
    null => const {'type': DBusString('separator')},
  };

  bool _has(int id) => id == _root || _rows.containsKey(id);

  /// Has its second row read [pause] from now on.
  Future<void> read(String pause) async {
    if (pause == _pause) return;
    _pause = pause;
    await emitSignal(_interface, 'ItemsPropertiesUpdated', [
      DBusArray(DBusSignature('(ia{sv})'), [
        for (final MapEntry(key: id, value: row) in _rows.entries)
          if (row == ClockPick.pause) _described(id),
      ]),
      DBusArray(DBusSignature('(ias)'), []),
    ]);
  }

  DBusStruct _described(int id) =>
      DBusStruct([DBusInt32(id), DBusDict.stringVariant(_propertiesOf(id))]);

  DBusStruct _laidOut(int id, {required bool rows}) => DBusStruct([
    DBusInt32(id),
    DBusDict.stringVariant(_propertiesOf(id)),
    DBusArray.variant([
      if (id == _root && rows)
        for (final row in _rows.keys) _laidOut(row, rows: false),
    ]),
  ]);

  void _heard(int id, String event) {
    if (event != 'clicked') return;
    if (_rows[id] case final pick?) picked(pick);
  }

  static final _unknown = DBusMethodErrorResponse(
    'com.canonical.dbusmenu.UnknownId',
  );

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != _interface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch ((call.name, call.values)) {
      case ('GetLayout', [DBusInt32(value: final id), final depth, _]):
        if (!_has(id)) return _unknown;
        return DBusMethodSuccessResponse([
          const DBusUint32(1),
          _laidOut(id, rows: depth.asInt32() != 0),
        ]);
      case ('GetGroupProperties', [final ids, _]):
        final asked = ids.asInt32Array().toList();
        return DBusMethodSuccessResponse([
          DBusArray(DBusSignature('(ia{sv})'), [
            for (final id in asked.isEmpty ? [_root, ..._rows.keys] : asked)
              if (_has(id)) _described(id),
          ]),
        ]);
      case (
        'GetProperty',
        [DBusInt32(value: final id), DBusString(value: final name)],
      ):
        final value = _has(id) ? _propertiesOf(id)[name] : null;
        if (value == null) return _unknown;
        return DBusMethodSuccessResponse([DBusVariant(value)]);
      case (
        'Event',
        [DBusInt32(value: final id), DBusString(value: final event), _, _],
      ):
        if (!_has(id)) return _unknown;
        _heard(id, event);
        return DBusMethodSuccessResponse();
      case ('EventGroup', [final events]):
        for (final event in events.asArray()) {
          final [id, name, ...] = event.asStruct();
          _heard(id.asInt32(), name.asString());
        }
        return DBusMethodSuccessResponse([DBusArray.int32(const [])]);
      case ('AboutToShow', _):
        return DBusMethodSuccessResponse([const DBusBoolean(false)]);
      case ('AboutToShowGroup', _):
        return DBusMethodSuccessResponse([
          DBusArray.int32(const []),
          DBusArray.int32(const []),
        ]);
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }

  static final _properties = <String, DBusValue>{
    'Version': const DBusUint32(3),
    'TextDirection': const DBusString('ltr'),
    'Status': const DBusString('normal'),
    'IconThemePath': DBusArray.string(const []),
  };

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async =>
      switch (_properties[name]) {
        final value? when interface == _interface => DBusGetPropertyResponse(
          value,
        ),
        _ => DBusMethodErrorResponse.unknownProperty(),
      };

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async =>
      DBusGetAllPropertiesResponse(
        interface == _interface ? _properties : const {},
      );
}
