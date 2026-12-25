import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/mac_install.dart';

// Ruddr's install on a Mac as the tests run it (A408): the app's own code on
// scratch folders, with macOS's tools as stand-ins and a runner that keeps
// what it's asked; and the offer in a first start's view, which a test ends.

/// The mark a download carries, as the stand-ins have it: a file in the app,
/// which `ditto` copies with it and `xattr -dr` takes off.
const downloadMark = 'com.apple.quarantine';

/// One Mac, in a scratch folder gone after the test: this Mac's
/// Applications, empty, and a home with none of its own yet.
final class ScratchMac {
  ScratchMac._(this.root);

  static Future<ScratchMac> make() async {
    final root = await Directory.systemTemp.createTemp('mac-install.');
    addTearDown(() async {
      await Process.run('chmod', ['-R', 'u+w', root.path]);
      await root.delete(recursive: true);
    });
    final mac = ScratchMac._(root.path);
    for (final folder in [mac.applications, '${mac.root}/home', mac.tools]) {
      await Directory(folder).create(recursive: true);
    }
    await mac.stand('ditto', r'cp -Rp "$1" "$2"');
    await mac.stand('codesign', 'exit 0');
    await mac.stand('plutil', r'cat "$5"');
    await mac.stand('xattr', r'rm -f "$3/$2"');
    return mac;
  }

  final String root;

  /// This Mac's Applications, and the one of your own.
  String get applications => '$root/Applications';
  String get ownApplications => '$root/home/Applications';

  String get tools => '$root/tools';

  /// The app's runner, which keeps what the install asked of it.
  final apps = KeptApps();

  /// Has [script] stand for macOS's own [tool].
  Future<void> stand(String tool, String script) async {
    await File('$tools/$tool').writeAsString('#!/bin/sh\n$script\n');
    await Process.run('chmod', ['+x', '$tools/$tool']);
  }

  /// Puts Ruddr's build [number] at [app], as Apple notarized it, with its
  /// ticket, and as a browser [downloaded] it when told; as another app of
  /// the name when [identifier] is another's.
  Future<String> ruddr(
    String app, {
    required int number,
    bool downloaded = false,
    String identifier = MacInstall.identifier,
  }) async {
    final files = {
      'Contents/Info.plist': jsonEncode({
        'CFBundleIdentifier': identifier,
        'CFBundleVersion': '$number',
      }),
      'Contents/MacOS/Ruddr': 'build $number',
      'Contents/CodeResources': 'the ticket of $number',
      if (downloaded) downloadMark: '',
    };
    for (final MapEntry(key: path, value: text) in files.entries) {
      final file = File('$app/$path');
      await file.create(recursive: true);
      await file.writeAsString(text);
    }
    return app;
  }

  /// Build [number]'s install, opened from [app].
  MacInstall installOf(String app, {required int number}) => MacInstall(
    app: app,
    number: number,
    folders: [applications, ownApplications],
    apps: apps,
    tools: tools,
  );

  /// Everything in [folder], hidden or not, each Ruddr by its program's
  /// words; none when it isn't there.
  Map<String, String?> holds(String folder) => {
    if (Directory(folder).existsSync())
      for (final each in Directory(folder).listSync())
        each.path.split('/').last: _said('${each.path}/Contents/MacOS/Ruddr'),
  };

  /// Whether the app at [app] carries a download's mark.
  bool marked(String app) => File('$app/$downloadMark').existsSync();

  static String? _said(String path) {
    final file = File(path);
    return file.existsSync() ? file.readAsStringSync() : null;
  }
}

/// A Mac that keeps what it's asked, whose open Ruddr quits when asked,
/// unless it [staysOpen].
class KeptApps implements MacApps {
  bool staysOpen = false;

  /// What it was asked, in turn: `register`, `register anew`, `end`, or `quit` or `open` and
  /// the app by its path.
  final asked = <String>[];

  /// How its server's login item stands as it's asked for: `registered` by
  /// that ask, `on` already, or `switchedOff`.
  String item = 'registered';

  @override
  Future<String?> registerServer({bool anew = false}) async {
    asked.add(anew ? 'register anew' : 'register');
    return anew ? 'registered' : item;
  }

  @override
  Future<void> openLoginItems() async => asked.add('login items');

  @override
  Future<void> open(String app) async => asked.add('open $app');

  @override
  Future<bool> quit(String app, {required Duration within}) async {
    asked.add('quit $app');
    return !staysOpen;
  }

  @override
  Future<void> end() async => asked.add('end');
}

/// What [install] couldn't do, in its words; none when it could.
Future<String?> refusalOf(MacInstall install) async {
  try {
    await install.install();
    return null;
  } on NotInstalled catch (error) {
    return error.why;
  }
}

/// An offer whose install goes on until the test ends it.
class HeldOffer implements InstallOffer {
  /// Each install asked, in turn.
  final installs = <Completer<void>>[];

  @override
  Future<void> install() {
    final asked = Completer<void>();
    installs.add(asked);
    return asked.future;
  }
}
