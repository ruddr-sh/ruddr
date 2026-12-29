import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppExitType;

import 'package:flutter/foundation.dart' show debugPrint, listEquals;
import 'package:flutter/services.dart' show PlatformException, ServicesBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'mac_send_key.dart';

// Ruddr goes into Applications on a Mac (platform.md, *How people get it*;
// first-release/c1; design page 107, *A Mac's first open*). macOS runs a
// downloaded app from a hidden, read-only copy, which goes, so a server
// registered from there breaks. Opened from anywhere but an Applications
// folder, Ruddr registers nothing and offers to install itself first
// (first_minutes.dart); in its place, it registers its server, and the
// first minutes go on.
//
// LetsMove and AppMover do this for other apps. Each shows an alert of its
// own, asks for an administrator's password, and replaces what's there
// whatever its version, so neither is used here.

/// What a first start offers before anything else: to install Ruddr where
/// it belongs, and open it there.
abstract interface class InstallOffer {
  /// Installs it, opens it there and ends this one; throws [NotInstalled]
  /// when it couldn't, what was there left as it was, and this one goes on.
  Future<void> install();
}

/// The offer this start makes, which `main` sets on a Mac; none in its
/// place, for a build of your own, or on another system.
final installOfferProvider = Provider<InstallOffer?>((ref) => null);

/// Ruddr couldn't be installed: [why], in a sentence.
final class NotInstalled implements Exception {
  const NotInstalled(this.why);

  final String why;

  @override
  String toString() => "Ruddr couldn't be installed: $why";
}

/// What the app asks of its own runner on a Mac, on its one channel
/// ([MacSendKey.channel]): its server's login item, and the apps macOS runs
/// (`macos/Runner/InstalledCopy.swift`).
class MacApps {
  const MacApps();

  /// Registers the server the app carries as a login item, unless you
  /// switched it off (`ServerLoginItem`; S308), and answers how the item
  /// stands: `registered` now, `on` already, `switchedOff`, or why it isn't
  /// one of these. With [anew], one that's on is registered again, which
  /// hands launchd its job (A539).
  Future<String?> registerServer({bool anew = false}) =>
      MacSendKey.channel.invokeMethod<String>('registerServer', anew);

  /// Opens System Settings at Login Items, where you switch the server off
  /// and on.
  Future<void> openLoginItems() =>
      MacSendKey.channel.invokeMethod<void>('openLoginItems');

  /// Opens [app] in front: the one that runs from there, else a new one.
  Future<void> open(String app) =>
      MacSendKey.channel.invokeMethod<void>('open', app);

  /// Asks the one that runs from [app] to quit, as ⌘Q does; whether none
  /// runs from there [within] that time.
  Future<bool> quit(String app, {required Duration within}) async =>
      await MacSendKey.channel.invokeMethod<bool>('quit', {
        'app': app,
        'within': within.inMilliseconds,
      }) ??
      false;

  /// Ends this app, as ⌘Q does: its window closed alone would leave it in
  /// the Dock (`AppDelegate`).
  Future<void> end() =>
      ServicesBinding.instance.exitApplication(AppExitType.required);
}

/// Ruddr opened on a Mac from anywhere but an Applications folder, which
/// installs itself in one:
///
/// - **This Mac's,** or, for someone who can't change it, the one in their
///   own folder, so macOS never asks for an administrator.
/// - **An older Ruddr there** quits, and is replaced; the same one or a
///   newer opens in its place.
/// - **The copy is checked before the old one goes:** its signature, and
///   the ticket Apple's notarization stapled to it.
final class MacInstall implements InstallOffer {
  const MacInstall({
    required this.app,
    required this.number,
    required this.folders,
    this.apps = const MacApps(),
    this.tools = '/usr/bin',
  });

  /// The app you opened, where macOS runs it from: its hidden copy, for a
  /// download. Install copies it from there on purpose. macOS mounts the
  /// download's own folder there, read-only, and the copy's signature and
  /// ticket are checked, so it's the same app. Only a call Apple doesn't
  /// publish finds the download itself, and macOS may ask you before the app
  /// reads it in Downloads, just as you press Install. Nothing is registered
  /// or opened from the hidden copy.
  final String app;

  /// Its build's number, which its `Info.plist` names as its version.
  final int number;

  /// The Applications folders, in the order they're tried: this Mac's, then
  /// the one of your own, made when it isn't there.
  final List<String> folders;

  final MacApps apps;

  /// Where macOS keeps `ditto`, `codesign`, `plutil` and `xattr`.
  final String tools;

  /// What it's named in its folder, whatever the download was named.
  static const name = 'Ruddr.app';

  /// What macOS knows it by, which tells a Ruddr from another app of the
  /// name.
  static const identifier = 'sh.ruddr.app';

  /// The mark macOS keeps on a download.
  static const _mark = 'com.apple.quarantine';

  /// How long a Ruddr that's open may take to quit.
  static const quitWithin = Duration(seconds: 10);

  /// A Mac's start: the offer of the app whose program [executable] is, or
  /// none where there's nothing to install, as in an Applications folder or
  /// for a build of your own, which names no [build] and [number]. With
  /// none, the server it carries is registered; with one, nothing is.
  static MacInstall? starting({
    required String executable,
    required String build,
    required int? number,
    required String? home,
    MacApps apps = const MacApps(),
  }) {
    final app = File(executable).parent.parent.parent.path;
    final folders = [
      '/Applications',
      if (home != null && home.isNotEmpty) '$home/Applications',
    ];
    if (build.isEmpty ||
        number == null ||
        folders.any((folder) => app.startsWith('$folder/'))) {
      unawaited(apps.registerServer());
      return null;
    }
    return MacInstall(app: app, number: number, folders: folders, apps: apps);
  }

  @override
  Future<void> install() async {
    try {
      await apps.open(await _installed());
      await apps.end();
    } on FileSystemException catch (error) {
      throw NotInstalled(switch (error) {
        PathAccessException() => _notAllowed,
        FileSystemException(osError: OSError(errorCode: 28)) => _noRoom,
        _ => _couldNot(error),
      });
    } on ProcessException catch (error) {
      throw NotInstalled(_couldNot(error));
    } on PlatformException catch (error) {
      throw NotInstalled(_couldNot(error));
    }
  }

  /// The Ruddr to open: one that's there already, the same or newer, or
  /// this one, once it's in its folder.
  Future<String> _installed() async {
    for (final folder in folders) {
      final there = '$folder/$name';
      final theirs = (await _read(there))?.number;
      if (theirs == null || theirs < number) continue;
      // This very build, which you've allowed: with a download's mark still
      // on it, macOS would run that one from a hidden copy too.
      if (theirs == number) {
        await _asks('xattr', ['-dr', _mark, there]);
      }
      return there;
    }
    late String refused;
    for (final folder in folders) {
      switch (await _refusal(folder)) {
        case null:
          return _putIn(folder);
        case final why:
          refused = why;
      }
    }
    throw NotInstalled(refused);
  }

  /// Why this one can't go into [folder]; null when it can.
  Future<String?> _refusal(String folder) async {
    if (folder != folders.first) await Directory(folder).create();
    final there = '$folder/$name';
    final taken = await Directory(there).exists();
    for (final path in [folder, if (taken) there]) {
      final writable = await Process.run('/bin/test', ['-w', path]);
      if (writable.exitCode != 0) return _notAllowed;
    }
    return taken && await _read(there) == null
        ? 'Another app there is named Ruddr.'
        : null;
  }

  /// Puts a copy of this one in [folder], in place of an older one there:
  /// made and checked beside it, then named, so that neither a copy cut
  /// short nor one that lost its signature takes its place.
  Future<String> _putIn(String folder) async {
    final there = Directory('$folder/$name');
    final making = await Directory(folder).createTemp('.Ruddr-');
    try {
      final copy = Directory('${making.path}/$name');
      // As macOS copies an app, its signature and its ticket with it, and a
      // download's mark, which goes, or macOS would run this one too from a
      // hidden copy.
      await _run('ditto', [app, copy.path]);
      await _asks('xattr', ['-dr', _mark, copy.path]);
      await _run('codesign', ['--verify', '--deep', '--strict', copy.path]);
      if (!listEquals(await _ticketOf(copy.path), await _ticketOf(app))) {
        throw const NotInstalled(_incomplete);
      }
      if (!await there.exists()) {
        await copy.rename(there.path);
        return there.path;
      }
      if (!await apps.quit(there.path, within: quitWithin)) {
        throw const NotInstalled("Quit the Ruddr that's open, then try again.");
      }
      final old = await there.rename('${making.path}/old.app');
      try {
        await copy.rename(there.path);
      } on FileSystemException {
        await old.rename(there.path);
        rethrow;
      }
      return there.path;
    } finally {
      try {
        await making.delete(recursive: true);
      } on FileSystemException {
        // What's left is hidden, and holds nothing in use.
      }
    }
  }

  /// The number of the Ruddr at [app], as its `Info.plist` names it, none
  /// for one that names none; null where there's no Ruddr.
  Future<({int? number})?> _read(String app) async {
    final said = await _asks('plutil', [
      ...['-convert', 'json', '-o', '-'],
      '$app/Contents/Info.plist',
    ]);
    if (said == null) return null;
    try {
      return switch (jsonDecode(said)) {
        {'CFBundleIdentifier': identifier, 'CFBundleVersion': final String n} =>
          (number: int.tryParse(n)),
        {'CFBundleIdentifier': identifier} => (number: null),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  /// The ticket stapled to [app], which its signature doesn't hold; null
  /// without one, as a build Apple didn't notarize.
  static Future<List<int>?> _ticketOf(String app) async {
    final ticket = File('$app/Contents/CodeResources');
    return await ticket.exists() ? ticket.readAsBytes() : null;
  }

  /// Why, where macOS doesn't let you write there.
  static const _notAllowed =
      "You don't have permission to change Applications.";

  /// Why, where the disk has no room for the copy.
  static const _noRoom = "There's no room left on the disk.";

  /// Why, where what came lacks its signature or Apple's ticket.
  static const _incomplete = 'The copy was incomplete. Download Ruddr again.';

  /// Why, for [error], in words of the app's own: macOS's are for the log.
  static String _couldNot(Object error) {
    debugPrint("Ruddr couldn't be installed: $error");
    return "macOS couldn't copy it. Try again.";
  }

  /// Runs [tool], one of macOS's own; [NotInstalled] when it fails, its own
  /// words for the log.
  Future<void> _run(String tool, List<String> arguments) async {
    final result = await Process.run('$tools/$tool', arguments);
    if (result.exitCode == 0) return;
    final words = '${result.stderr}'.trim();
    final said = _couldNot('$tool ended with ${result.exitCode}: $words');
    throw NotInstalled(
      tool == 'codesign'
          ? _incomplete
          : words.contains('Permission denied')
          ? _notAllowed
          : words.contains('No space left on device')
          ? _noRoom
          : said,
    );
  }

  /// What [tool], one of macOS's own, answers; null when it fails.
  Future<String?> _asks(String tool, List<String> arguments) async {
    final result = await Process.run('$tools/$tool', arguments);
    return result.exitCode == 0 ? '${result.stdout}' : null;
  }
}
