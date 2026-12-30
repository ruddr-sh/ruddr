import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import 'programs.dart';
import 'window_place.dart' show KeptWhole, keptFileHere, writeWhole;

/// The folders the system's dialogs open on (L643): each kind of dialog, by
/// a name of its own, as `picture`, on the folder you last took something
/// from in one of that kind, on this device; the first time, or once that
/// folder is gone, on the one its kind starts on; and with that nowhere
/// either, on your home folder. The app names one each time, on every
/// desktop: left to itself, Windows' dialog opens where the app started,
/// `C:\Windows\System32` for an installed one.
class DialogFolders {
  const DialogFolders({this.file, required this.home});

  /// The file this device keeps the last folders in; null keeps none.
  final DialogFoldersFile? file;

  /// Your home folder, null where the system names none.
  final String? home;

  /// The folder a [kind] of dialog opens on now, [first] the one it starts
  /// on, asked only where it's needed; null with none of them there, for the
  /// system's own.
  Future<String?> openOn(
    String kind, {
    required FutureOr<String?> Function() first,
  }) async {
    for (final asks in <FutureOr<String?> Function()>[
      () async => (await _kept())[kind],
      first,
      () => home,
    ]) {
      final folder = await asks();
      if (folder != null && await Directory(folder).exists()) return folder;
    }
    return null;
  }

  /// Keeps the folder of [path], a file you took in a [kind] of dialog, for
  /// the next of that kind.
  Future<void> took(String kind, String path) async =>
      file?.keep({...await _kept(), kind: File(path).parent.path});

  Future<Map<String, String>> _kept() async =>
      file?.held ?? await file?.read() ?? const {};
}

/// The file this device keeps its dialogs' last folders in, beside the
/// window's other files ([keptFileHere]).
class DialogFoldersFile with KeptWhole<Map<String, String>> {
  DialogFoldersFile(this.file);

  final File file;

  /// `dialogs.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static DialogFoldersFile? here() => switch (keptFileHere('dialogs.json')) {
    final file? => DialogFoldersFile(file),
    null => null,
  };

  /// Each kind's last folder; none while none is kept, or what's kept can't
  /// be read as them.
  @override
  Future<Map<String, String>> read() async {
    try {
      if (jsonDecode(await file.readAsString()) case {
        'last': final Map<String, Object?> last,
      }) {
        return {
          for (final MapEntry(key: kind, value: folder) in last.entries)
            if (folder case final String folder) kind: folder,
        };
      }
    } on FileSystemException {
      // None kept yet.
    } on FormatException {
      // Not folders.
    }
    return const {};
  }

  /// Keeps [folders], whole or not at all ([writeWhole]).
  @override
  Future<void> write(Map<String, String> folders) =>
      writeWhole(file, jsonEncode({'last': folders}));
}

/// Where this device keeps its dialogs' last folders, which `main` sets;
/// none in tests, unless one gives it.
final dialogFoldersFileProvider = Provider<DialogFoldersFile?>((ref) => null);

/// Your home folder on this computer; null where its system names none.
String? homeHere() =>
    Platform.environment[Platform.isWindows ? 'USERPROFILE' : 'HOME'];

/// Your Pictures folder on this computer, as its system names it: Windows
/// may keep it in OneDrive or on another drive, and Linux by a name in your
/// language, as its `xdg-user-dir` says, which a test names its own of. Null
/// where the system names none, or doesn't answer (A683).
Future<String?> picturesHere({String xdgUserDir = 'xdg-user-dir'}) async {
  if (Platform.isWindows) return _windowsPictures();
  if (Platform.isLinux) return _linuxPictures(xdgUserDir);
  final home = homeHere();
  return home == null ? null : '$home/Pictures';
}

/// How long Linux may take to name it: it reads one small file, and your press
/// of the clip waits on it.
const _namesWithin = Duration(seconds: 5);

/// What [xdgUserDir] says of Pictures; none on a Linux without it.
Future<String?> _linuxPictures(String xdgUserDir) async {
  try {
    final ran = await runWithin(xdgUserDir, ['PICTURES'], within: _namesWithin);
    final path = ran?.out.split('\n').first ?? '';
    return path.isEmpty ? null : path;
  } on ProcessException {
    return null;
  }
}

/// Windows' answer for the folder it knows as Pictures.
String? _windowsPictures() => using((arena) {
  final ask = DynamicLibrary.open('shell32.dll')
      .lookupFunction<
        Int32 Function(Pointer<Uint8>, Uint32, IntPtr, Pointer<Pointer<Utf16>>),
        int Function(Pointer<Uint8>, int, int, Pointer<Pointer<Utf16>>)
      >('SHGetKnownFolderPath');
  final free = DynamicLibrary.open('ole32.dll')
      .lookupFunction<Void Function(Pointer), void Function(Pointer)>(
        'CoTaskMemFree',
      );
  final id = arena<Uint8>(_pictures.length)
    ..asTypedList(_pictures.length).setAll(0, _pictures);
  final path = arena<Pointer<Utf16>>()..value = nullptr;
  try {
    return ask(id, 0, 0, path) == 0 ? path.value.toDartString() : null;
  } finally {
    // Windows' to free, whatever it answered.
    free(path.value);
  }
});

/// FOLDERID_Pictures, {33E28130-4E1E-4676-835A-98395C3BC3BB}, as Windows
/// lays a GUID out.
const _pictures = [
  0x30, 0x81, 0xE2, 0x33, 0x1E, 0x4E, 0x76, 0x46, //
  0x83, 0x5A, 0x98, 0x39, 0x5C, 0x3B, 0xC3, 0xBB,
];
