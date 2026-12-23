import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// The package of Windows' own the app runs from (release/p1 A;
/// platform.md, *How people get it*), as the Microsoft Store installs it:
/// what it changes in the app follows from it. Its start at sign-in is the
/// package's (`sign_in_start.dart`), its notifications answer to its
/// identity (`system_notifications.dart`), and its files stay in its own
/// folder ([keepsIn]). An install of the owner's or a build of your own has
/// none.
final class WindowsPackage {
  const WindowsPackage(this.appUserModelId);

  /// The app's ID with Windows, which its package gives it:
  /// `<the package's family>!<the app in it>`.
  final String appUserModelId;

  /// The package's family, the same in each of its versions.
  String get family => appUserModelId.split('!').first;

  /// The package's own folder in [localAppData], Windows' local app data,
  /// which goes as the package is removed.
  String keepsIn(String localAppData) =>
      [localAppData, 'Packages', family, 'LocalState'].join(r'\');

  /// The package this app runs from, which Windows is asked once, as the app
  /// starts; none for one that has no package, and none off Windows.
  static final WindowsPackage? here = Platform.isWindows ? _asked() : null;

  static WindowsPackage? _asked() => using((arena) {
    final ask = DynamicLibrary.open('kernel32.dll')
        .lookupFunction<
          Int32 Function(Pointer<Uint32>, Pointer<Utf16>),
          int Function(Pointer<Uint32>, Pointer<Utf16>)
        >('GetCurrentApplicationUserModelId');
    final length = arena<Uint32>()..value = _longest;
    final id = arena<Uint16>(_longest).cast<Utf16>();
    // Any answer but 0 is APPMODEL_ERROR_NO_APPLICATION, no package's.
    return ask(length, id) == 0 ? WindowsPackage(id.toDartString()) : null;
  });

  /// APPLICATION_USER_MODEL_ID_MAX_LENGTH, its closing zero included.
  static const _longest = 130;
}

/// The folder the app keeps its files in on Windows, `ruddr` in it: Windows'
/// local app data, or, in a package, the package's own there, given as
/// Windows gives [localAppData]; null without it.
String? windowsKeepsIn(String? localAppData, WindowsPackage? package) =>
    localAppData == null || localAppData.isEmpty
    ? null
    : package?.keepsIn(localAppData) ?? localAppData;
