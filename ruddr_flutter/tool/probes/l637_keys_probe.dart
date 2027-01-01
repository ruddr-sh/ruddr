/// What each system's reader of the keyboard's layout gives (L637), for the
/// four layouts of docs/probes' table: it turns the system to each, reads it
/// as the app does, and prints the shortcuts' names and how long the read
/// took. On Linux, where tool/ci/look_keys.sh sets the layouts up before it
/// starts, it prints what it reads, and again at each key that changes it.
// Its words go where each system's log takes them.
// ignore_for_file: avoid_print
library;

import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/key_layout_reader.dart';
import 'package:ruddr_flutter/src/widgets/key_layout.dart';
import 'package:ruddr_flutter/src/widgets/sign_key.dart';

/// The Linux layout the script set up, as it names it.
const _setUp = String.fromEnvironment('LAYOUT');

Future<void> main() async {
  runApp(
    ProviderScope(
      overrides: [
        keyLayoutReaderProvider.overrideWithValue(KeyLayoutReader.here()),
      ],
      child: const MaterialApp(
        home: KeyLayoutWatch(
          child: Focus(autofocus: true, child: ColoredBox(color: Colors.white)),
        ),
      ),
    ),
  );
  await Future<void>.delayed(const Duration(seconds: 2));
  if (Platform.isLinux) return _onLinux();
  final reader = KeyLayoutReader.here()!;
  final turnTo = Platform.isWindows ? _windowsTurn : _macTurn;
  final keyboards = Platform.isMacOS ? _macKeyboards : const {'': 0};
  for (final MapEntry(key: keyboard, value: kind) in keyboards.entries) {
    if (Platform.isMacOS) _setMacKeyboard(kind);
    for (final layout in ['US', 'Brazilian', 'German', 'French']) {
      final turned = turnTo(layout);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final first = Stopwatch()..start();
      final read = reader.read();
      first.stop();
      final again = Stopwatch()..start();
      final same = identical(reader.read(), read);
      again.stop();
      _tell('$layout $keyboard'.trim(), read);
      print(
        'KEYS   turned: $turned; read in ${first.elapsedMicroseconds} µs, '
        'again in ${again.elapsedMicroseconds} µs, the same: $same',
      );
    }
  }
  exit(0);
}

void _tell(String layout, KeyLayout? read) {
  if (read == null) return print('KEYS $layout: not read');
  String of(SignKey key) {
    final (:cap, :shift) = key.on(read);
    return '${shift ? 'Shift+' : ''}$cap';
  }

  print(
    'KEYS $layout: terminal ${of(const BackquoteKey(control: true))}, '
    'new terminal ${of(const BackquoteKey(control: true, shift: true))}, '
    'keys ${of(const SlashKey(control: true))}; '
    'left of 1 is ${read.leftOfOne.debugName}, '
    '` on ${read.typing('`')?.debugName}, '
    '/ on ${(read.typing('/') ?? read.typingShifted('/'))?.debugName}',
  );
}

/// Tells what it reads now and at each change, for the keys the script
/// presses, and ends.
Future<void> _onLinux() async {
  _tell(_setUp, KeyLayout.now.value);
  KeyLayout.now.addListener(
    () => _tell('$_setUp, turned', KeyLayout.now.value),
  );
  HardwareKeyboard.instance.addHandler((key) {
    print('KEYS   pressed ${key.physicalKey.debugName}: ${key.character}');
    return false;
  });
  print('KEYS ready');
  await Future<void>.delayed(const Duration(seconds: 12));
  exit(0);
}

/// Turns this thread to [layout], as Win+Space does.
bool _windowsTurn(String layout) => using((arena) {
  final load = DynamicLibrary.open('user32.dll')
      .lookupFunction<
        IntPtr Function(Pointer<Utf16>, Uint32),
        int Function(Pointer<Utf16>, int)
      >('LoadKeyboardLayoutW');
  final id = switch (layout) {
    'Brazilian' => '00010416',
    'German' => '00000407',
    'French' => '0000040c',
    _ => '00000409',
  };
  // KLF_ACTIVATE.
  return load(id.toNativeUtf16(allocator: arena), 1) != 0;
});

/// A US keyboard, as Apple numbers one, and one from outside it, whose key
/// left of 1 is another.
const _macKeyboards = {'on a US keyboard': 40, 'on an ISO keyboard': 41};

final _carbon = DynamicLibrary.open(
  '/System/Library/Frameworks/Carbon.framework/Carbon',
);
final _foundation = DynamicLibrary.open(
  '/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation',
);

void _setMacKeyboard(int kind) =>
    _carbon.lookupFunction<Void Function(Uint8), void Function(int)>(
      'LMSetKbdType',
    )(kind);

/// Turns this Mac to [layout], as its input menu does.
bool _macTurn(String layout) => using((arena) {
  final all = _carbon
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>, Uint8),
        Pointer<Void> Function(Pointer<Void>, int)
      >('TISCreateInputSourceList')(nullptr, 1);
  final count = _foundation
      .lookupFunction<
        Long Function(Pointer<Void>),
        int Function(Pointer<Void>)
      >('CFArrayGetCount')(all);
  final at = _foundation
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>, Long),
        Pointer<Void> Function(Pointer<Void>, int)
      >('CFArrayGetValueAtIndex');
  final propertyOf = _carbon
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>, Pointer<Void>),
        Pointer<Void> Function(Pointer<Void>, Pointer<Void>)
      >('TISGetInputSourceProperty');
  final idKey = _carbon
      .lookup<Pointer<Void>>('kTISPropertyInputSourceID')
      .value;
  final read = _foundation
      .lookupFunction<
        Uint8 Function(Pointer<Void>, Pointer<Utf8>, Long, Uint32),
        int Function(Pointer<Void>, Pointer<Utf8>, int, int)
      >('CFStringGetCString');
  final text = arena<Uint8>(256).cast<Utf8>();
  const utf8 = 0x08000100;
  int Function(Pointer<Void>) told(String name) =>
      _carbon.lookupFunction<
        Int32 Function(Pointer<Void>),
        int Function(Pointer<Void>)
      >(name);
  final wanted = switch (layout) {
    'Brazilian' => 'com.apple.keylayout.Brazilian-ABNT2',
    _ => 'com.apple.keylayout.$layout',
  };
  for (var each = 0; each < count; each++) {
    final source = at(all, each);
    if (read(propertyOf(source, idKey), text, 256, utf8) == 0) continue;
    final id = text.toDartString();
    if (id != wanted) {
      if (id.contains('razil')) print('KEYS   there is also $id');
      continue;
    }
    final enabled = told('TISEnableInputSource')(source);
    final selected = told('TISSelectInputSource')(source);
    return enabled == 0 && selected == 0;
  }
  return false;
});
