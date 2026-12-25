import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../widgets/key_layout.dart';

/// Reads the layout of the keyboard you type on from the system.
abstract interface class KeyLayoutReader {
  /// This computer's, Windows', a Mac's or Linux's; null elsewhere.
  static KeyLayoutReader? here() {
    if (Platform.isWindows) return _WindowsLayout();
    if (Platform.isMacOS) return _MacLayout();
    if (Platform.isLinux) return _LinuxLayout.open();
    return null;
  }

  /// The layout now, the same one until it changes, [key] being the one
  /// that has it asked, if any; null where the system doesn't tell.
  KeyLayout? read([KeyEvent? key]);
}

/// What reads the layout, which the desktop's start gives; none on the
/// phone, whose shortcuts are named as on a US keyboard.
final keyLayoutReaderProvider = Provider<KeyLayoutReader?>((ref) => null);

/// Keeps [KeyLayout.now] the layout you type with, over the window: read
/// once the window has drawn, then at each key, each move or press of the
/// pointer, and as you come back to the window, so that no name is read
/// before it's right. No system tells every app of a change. Never in a
/// frame, and a layout that's the same is read by its number alone.
class KeyLayoutWatch extends HookConsumerWidget {
  const KeyLayoutWatch({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reader = ref.watch(keyLayoutReaderProvider);
    useEffect(() {
      if (reader == null) return null;
      void read([KeyEvent? key]) =>
          KeyLayout.now.value = reader.read(key) ?? KeyLayout.unread;
      bool pressed(KeyEvent key) {
        read(key);
        return false;
      }

      void pointed(PointerEvent _) => read();
      final first = Timer(Duration.zero, read);
      final life = AppLifecycleListener(onResume: read);
      final pointer = GestureBinding.instance.pointerRouter;
      HardwareKeyboard.instance.addHandler(pressed);
      pointer.addGlobalRoute(pointed);
      return () {
        first.cancel();
        life.dispose();
        HardwareKeyboard.instance.removeHandler(pressed);
        pointer.removeGlobalRoute(pointed);
        KeyLayout.now.value = KeyLayout.unread;
      };
    }, [reader]);
    return child;
  }
}

/// Whether [key] is a letter's, a digit's or a mark's, and not the number
/// pad's, by its USB number.
bool _types(PhysicalKeyboardKey key) => switch (key.usbHidUsage) {
  >= 0x00070004 && <= 0x00070027 => true,
  >= 0x0007002d && <= 0x00070038 => true,
  0x00070064 || 0x00070087 => true,
  _ => false,
};

/// The keys that type among [keys], a system's own number of each.
Map<int, PhysicalKeyboardKey> _typingOf(Map<int, PhysicalKeyboardKey> keys) => {
  for (final MapEntry(key: code, value: key) in keys.entries)
    if (_types(key)) code: key,
};

/// Windows' layout of the thread that asks, which is the window's own, as
/// Flutter runs Dart on it.
final class _WindowsLayout implements KeyLayoutReader {
  static final _keys = _typingOf(kWindowsToPhysicalKey);

  final _user = DynamicLibrary.open('user32.dll');

  late final _layoutOf = _user
      .lookupFunction<IntPtr Function(Uint32), int Function(int)>(
        'GetKeyboardLayout',
      );
  late final _keyAt = _user
      .lookupFunction<
        Uint32 Function(Uint32, Uint32, IntPtr),
        int Function(int, int, int)
      >('MapVirtualKeyExW');
  late final _toUnicode = _user
      .lookupFunction<
        Int32 Function(
          Uint32,
          Uint32,
          Pointer<Uint8>,
          Pointer<Uint16>,
          Int32,
          Uint32,
          IntPtr,
        ),
        int Function(int, int, Pointer<Uint8>, Pointer<Uint16>, int, int, int)
      >('ToUnicodeEx');

  /// MAPVK_VSC_TO_VK_EX.
  static const _byPlace = 3;
  static const _shift = 0x10;

  /// Leaves the accent you may be in the middle of as it is (Windows 10's
  /// 1607 and later).
  static const _asItWas = 1 << 2;

  int? _of;
  KeyLayout _read = KeyLayout.unread;

  @override
  KeyLayout read([KeyEvent? key]) {
    final layout = _layoutOf(0);
    if (layout == _of) return _read;
    _of = layout;
    return _read = using((arena) {
      final held = arena<Uint8>(256);
      final typed = arena<Uint16>(8);
      String typing(int place, {required bool shift}) {
        held[_shift] = shift ? 0x80 : 0;
        // As many characters as it types, or fewer than none for an accent
        // that waits.
        final count = _toUnicode(
          _keyAt(place, _byPlace, layout),
          place,
          held,
          typed,
          8,
          _asItWas,
          layout,
        );
        return count.abs() == 1 ? _signOf(typed[0]) : '';
      }

      return KeyLayout({
        for (final MapEntry(key: place, value: key) in _keys.entries)
          key: (
            alone: typing(place, shift: false),
            shifted: typing(place, shift: true),
          ),
      });
    });
  }
}

/// macOS' layout, by Carbon's own reading, as Flutter's engine reads it.
final class _MacLayout implements KeyLayoutReader {
  static final _keys = _typingOf(kMacOsToPhysicalKey);

  final _carbon = DynamicLibrary.open(
    '/System/Library/Frameworks/Carbon.framework/Carbon',
  );
  final _foundation = DynamicLibrary.open(
    '/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation',
  );

  late final _copySource = _carbon
      .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
        'TISCopyCurrentKeyboardLayoutInputSource',
      );
  late final _propertyOf = _carbon
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>, Pointer<Void>),
        Pointer<Void> Function(Pointer<Void>, Pointer<Void>)
      >('TISGetInputSourceProperty');
  late final _layoutData = _carbon
      .lookup<Pointer<Void>>('kTISPropertyUnicodeKeyLayoutData')
      .value;
  late final _keyboard = _carbon
      .lookupFunction<Uint8 Function(), int Function()>('LMGetKbdType');
  late final _kindOf = _carbon
      .lookupFunction<Uint32 Function(Int16), int Function(int)>(
        'KBGetLayoutType',
      );
  late final _translate = _carbon
      .lookupFunction<
        Int32 Function(
          Pointer<Void>,
          Uint16,
          Uint16,
          Uint32,
          Uint32,
          Uint32,
          Pointer<Uint32>,
          UnsignedLong,
          Pointer<UnsignedLong>,
          Pointer<Uint16>,
        ),
        int Function(
          Pointer<Void>,
          int,
          int,
          int,
          int,
          int,
          Pointer<Uint32>,
          int,
          Pointer<UnsignedLong>,
          Pointer<Uint16>,
        )
      >('UCKeyTranslate');
  late final _bytesOf = _foundation
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>),
        Pointer<Void> Function(Pointer<Void>)
      >('CFDataGetBytePtr');
  late final _same = _foundation
      .lookupFunction<
        Uint8 Function(Pointer<Void>, Pointer<Void>),
        int Function(Pointer<Void>, Pointer<Void>)
      >('CFEqual');
  late final _release = _foundation
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('CFRelease');

  /// Shift, as UCKeyTranslate takes what's held: an event's bits, a byte
  /// down.
  static const _shift = 0x0200 >> 8;

  /// kUCKeyTranslateNoDeadKeysMask: an accent that waits comes at once.
  static const _noWaiting = 1;

  /// kKeyboardISO: 'ISO ', a keyboard outside the US and Japan.
  static const _iso = 0x49534f20;

  /// The key between / and the right Shift, which ABNT2's keyboard has.
  static const _abnt2Slash = 0x5e;

  /// The layout [_read] is of, kept from the system's own release of it, and
  /// the keyboard it's on.
  Pointer<Void> _of = nullptr;
  int? _on;
  KeyLayout _read = KeyLayout.unread;

  @override
  KeyLayout read([KeyEvent? key]) {
    final source = _copySource();
    if (source == nullptr) return KeyLayout.unread;
    final keyboard = _keyboard();
    if (_of != nullptr && keyboard == _on && _same(source, _of) != 0) {
      _release(source);
      return _read;
    }
    if (_of != nullptr) _release(_of);
    _of = source;
    _on = keyboard;
    final data = _propertyOf(source, _layoutData);
    if (data == nullptr) return _read = KeyLayout.unread;
    final layout = _bytesOf(data);
    return _read = using((arena) {
      final waiting = arena<Uint32>();
      final count = arena<UnsignedLong>();
      final typed = arena<Uint16>(4);
      String typing(int code, {required bool shift}) {
        waiting.value = 0;
        count.value = 0;
        final status = _translate(
          layout,
          code,
          0,
          shift ? _shift : 0,
          keyboard,
          _noWaiting,
          waiting,
          4,
          count,
          typed,
        );
        return status == 0 && count.value == 1 ? _signOf(typed[0]) : '';
      }

      // A Brazilian ABNT2 layout, the one with / on a key of its own, is a
      // PC's keyboard's, whose keys macOS numbers as a US one's.
      final iso =
          _kindOf(keyboard) == _iso && typing(_abnt2Slash, shift: false) != '/';
      return KeyLayout(
        {
          for (final MapEntry(key: code, value: key) in _keys.entries)
            // A US keyboard has no such key, though its layout lists one.
            if (iso || key != PhysicalKeyboardKey.intlBackslash)
              key: (
                alone: typing(code, shift: false),
                shifted: typing(code, shift: true),
              ),
        },
        leftOfOne: iso
            ? PhysicalKeyboardKey.intlBackslash
            : PhysicalKeyboardKey.backquote,
      );
    });
  }
}

/// A key's place in a layout, as GDK gives one: its number, which of the
/// layouts you've set up, and 0 for the key alone, 1 for it with Shift.
final class _GdkKey extends Struct {
  @Uint32()
  external int code;

  @Int32()
  external int group;

  @Int32()
  external int level;
}

/// Linux's layout, by the GDK the app's own window runs on. GDK holds every
/// layout you've set up and tells an app none as the one in use, so it's the
/// first, until a key types what only another has there.
final class _LinuxLayout implements KeyLayoutReader {
  _LinuxLayout._(this._gdk);

  /// Null in a process with no GDK.
  static _LinuxLayout? open() {
    final gdk = DynamicLibrary.process();
    return gdk.providesSymbol('gdk_keymap_get_entries_for_keycode')
        ? _LinuxLayout._(gdk)
        : null;
  }

  static final _keys = _typingOf(kLinuxToPhysicalKey);

  final DynamicLibrary _gdk;

  late final _display = _gdk
      .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
        'gdk_display_get_default',
      );
  late final _keymapOf = _gdk
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>),
        Pointer<Void> Function(Pointer<Void>)
      >('gdk_keymap_get_for_display');
  late final _entriesOf = _gdk
      .lookupFunction<
        Int32 Function(
          Pointer<Void>,
          Uint32,
          Pointer<Pointer<_GdkKey>>,
          Pointer<Pointer<Uint32>>,
          Pointer<Int32>,
        ),
        int Function(
          Pointer<Void>,
          int,
          Pointer<Pointer<_GdkKey>>,
          Pointer<Pointer<Uint32>>,
          Pointer<Int32>,
        )
      >('gdk_keymap_get_entries_for_keycode');
  late final _character = _gdk
      .lookupFunction<Uint32 Function(Uint32), int Function(int)>(
        'gdk_keyval_to_unicode',
      );
  late final _free = _gdk
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('g_free');

  /// The accents that wait for the letter after them, by GDK's number.
  static const _waiting = {
    0xfe50: '`',
    0xfe51: '´',
    0xfe52: '^',
    0xfe53: '~',
    0xfe57: '¨',
    0xfe58: '°',
    0xfe5a: 'ˇ',
    0xfe5b: '¸',
  };

  KeyLayout? _read;

  @override
  KeyLayout read([KeyEvent? key]) {
    final read = _read;
    if (read == null) {
      return _read = _setUp().firstOrNull ?? KeyLayout.unread;
    }
    final typed = key is KeyDownEvent ? key.character : null;
    if (typed == null ||
        typed.length != 1 ||
        _signOf(typed.codeUnitAt(0)).isEmpty ||
        !_types(key!.physicalKey) ||
        read.types(key.physicalKey, typed)) {
      return read;
    }
    return _read =
        _setUp()
            .where((layout) => layout.types(key.physicalKey, typed))
            .firstOrNull ??
        read;
  }

  /// The layouts you've set up, in their order.
  List<KeyLayout> _setUp() {
    final display = _display();
    if (display == nullptr) return const [];
    final keymap = _keymapOf(display);
    final layouts = <int, Map<PhysicalKeyboardKey, KeySigns>>{};
    using((arena) {
      final places = arena<Pointer<_GdkKey>>();
      final values = arena<Pointer<Uint32>>();
      final count = arena<Int32>();
      for (final MapEntry(key: code, value: key) in _keys.entries) {
        if (_entriesOf(keymap, code, places, values, count) == 0) continue;
        for (var each = 0; each < count.value; each++) {
          final (:group, :level) = (
            group: (places.value + each).ref.group,
            level: (places.value + each).ref.level,
          );
          if (level > 1) continue;
          final value = values.value[each];
          final sign = _waiting[value] ?? _signOf(_character(value));
          final signs = layouts.putIfAbsent(group, () => {});
          final (:alone, :shifted) = signs[key] ?? (alone: '', shifted: '');
          signs[key] = level == 0
              ? (alone: sign, shifted: shifted)
              : (alone: alone, shifted: sign);
        }
        _free(places.value.cast());
        _free(values.value.cast());
      }
    });
    return [
      for (final group in layouts.keys.toList()..sort())
        KeyLayout(layouts[group]!),
    ];
  }
}

/// [code] as the sign it draws, or none for a control's.
String _signOf(int code) =>
    code <= 0x20 || code == 0x7f ? '' : String.fromCharCode(code);
