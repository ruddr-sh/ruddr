import 'dart:ffi';

import 'package:ffi/ffi.dart';

// HKEY_CURRENT_USER as a test on Windows seeds and reads it, through
// dart:ffi, in a scratch key of its own (A195): never the owner's Run key.

final _advapi32 = DynamicLibrary.open('advapi32.dll');

final _create = _advapi32
    .lookupFunction<
      Int32 Function(
        IntPtr,
        Pointer<Utf16>,
        Uint32,
        Pointer<Utf16>,
        Uint32,
        Uint32,
        Pointer<Void>,
        Pointer<IntPtr>,
        Pointer<Uint32>,
      ),
      int Function(
        int,
        Pointer<Utf16>,
        int,
        Pointer<Utf16>,
        int,
        int,
        Pointer<Void>,
        Pointer<IntPtr>,
        Pointer<Uint32>,
      )
    >('RegCreateKeyExW');
final _set = _advapi32
    .lookupFunction<
      Int32 Function(
        IntPtr,
        Pointer<Utf16>,
        Uint32,
        Uint32,
        Pointer<Uint8>,
        Uint32,
      ),
      int Function(int, Pointer<Utf16>, int, int, Pointer<Uint8>, int)
    >('RegSetValueExW');
final _get = _advapi32
    .lookupFunction<
      Int32 Function(
        IntPtr,
        Pointer<Utf16>,
        Pointer<Utf16>,
        Uint32,
        Pointer<Uint32>,
        Pointer<Uint8>,
        Pointer<Uint32>,
      ),
      int Function(
        int,
        Pointer<Utf16>,
        Pointer<Utf16>,
        int,
        Pointer<Uint32>,
        Pointer<Uint8>,
        Pointer<Uint32>,
      )
    >('RegGetValueW');
final _deleteTree = _advapi32
    .lookupFunction<
      Int32 Function(IntPtr, Pointer<Utf16>),
      int Function(int, Pointer<Utf16>)
    >('RegDeleteTreeW');
final _close = _advapi32
    .lookupFunction<Int32 Function(IntPtr), int Function(int)>('RegCloseKey');

/// HKEY_CURRENT_USER, widened as Windows widens it.
const _currentUser = 0x80000001 - 0x100000000;

const _keySetValue = 0x0002;
const _regSz = 1;
const _regBinary = 3;
const _anyType = 0xFFFF;

/// Sets [name] in HKEY_CURRENT_USER's [key], made when missing, to the
/// bytes [value], as Startup apps sets a switch.
void seedBytes(String key, String name, List<int> value) => using((arena) {
  final opened = arena<IntPtr>();
  final created = _create(
    _currentUser,
    key.toNativeUtf16(allocator: arena),
    0,
    nullptr,
    0,
    _keySetValue,
    nullptr,
    opened,
    nullptr,
  );
  if (created != 0) throw StateError('RegCreateKeyExW: $created');
  try {
    final data = arena<Uint8>(value.length)
      ..asTypedList(value.length).setAll(0, value);
    final set = _set(
      opened.value,
      name.toNativeUtf16(allocator: arena),
      0,
      _regBinary,
      data,
      value.length,
    );
    if (set != 0) throw StateError('RegSetValueExW: $set');
  } finally {
    _close(opened.value);
  }
});

/// What [name] in HKEY_CURRENT_USER's [key] holds: a string, or bytes;
/// null for none.
Object? registryValueOf(String key, String name) => using((arena) {
  final keyName = key.toNativeUtf16(allocator: arena);
  final valueName = name.toNativeUtf16(allocator: arena);
  final type = arena<Uint32>();
  final size = arena<Uint32>();
  if (_get(_currentUser, keyName, valueName, _anyType, type, nullptr, size) !=
      0) {
    return null;
  }
  final data = arena<Uint8>(size.value);
  final read = _get(
    _currentUser,
    keyName,
    valueName,
    _anyType,
    type,
    data,
    size,
  );
  if (read != 0) throw StateError('RegGetValueW: $read');
  return switch (type.value) {
    _regSz => data.cast<Utf16>().toDartString(),
    _ => [...data.asTypedList(size.value)],
  };
});

/// Removes HKEY_CURRENT_USER's [key], with all it holds.
void deleteKey(String key) => using((arena) {
  _deleteTree(_currentUser, key.toNativeUtf16(allocator: arena));
});
