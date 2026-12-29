import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The system's file dialog as its plugin has it, in which [picks] are
/// picked. On a Mac, for an app signed with no entitlement to the files you
/// pick, it refuses until it's told to skip its check.
class FakeFileDialog extends FilePickerPlatform {
  FakeFileDialog(this.picks);

  /// This one in the system's place, until the test ends.
  factory FakeFileDialog.inPlace(List<PlatformFile> picks) {
    final own = FilePickerPlatform.instance;
    addTearDown(() => FilePickerPlatform.instance = own);
    final dialog = FakeFileDialog(picks);
    FilePickerPlatform.instance = dialog;
    return dialog;
  }

  List<PlatformFile> picks;

  /// The folder each opened on, in turn; null for the system's own.
  final openedOn = <String?>[];

  var _checks = true;

  @override
  Future<void> skipEntitlementsChecks() async => _checks = false;

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    if (_checks) {
      throw PlatformException(
        code: 'ENTITLEMENT_NOT_FOUND',
        message:
            'Either the Read-Only or Read-Write entitlement is required '
            'for this action.',
      );
    }
    openedOn.add(initialDirectory);
    return picks;
  }
}

/// The file at [path], as a dialog gives it, holding [bytes].
final class PickedFile extends PlatformFile {
  PickedFile(this.path, Uint8List this.bytes);

  /// The one at [path], picked and then deleted.
  PickedFile.gone(this.path) : bytes = null;

  @override
  final String path;

  final Uint8List? bytes;

  @override
  Uri get uri => Uri.file(path);

  @override
  String get name => File(path).uri.pathSegments.last;

  @override
  Future<Uint8List> readAsBytes() async =>
      bytes ?? (throw PathNotFoundException(path, const OSError()));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
