import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview_linux/flutter_inappwebview_linux.dart';
import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/shell/linux_web_kit.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart'
    show PageRoot, WebPageWeb;

import 'pages.dart' show FakePageWeb;

// The WebKit the app carries on Linux as the tests stand it in (A485): beside
// an app in a scratch folder, on a Linux of the test's own, or as the window
// hears of it.

/// A Linux with an app on it that carries a WebKit, in a scratch folder gone
/// after the test: what its page-sandbox does, and what the plugin was asked
/// to load, stay on record.
final class LinuxPc {
  LinuxPc._(this.root);

  /// One with bubblewrap and xdg-dbus-proxy, whose sandbox holds, unless told
  /// otherwise.
  static Future<LinuxPc> make() async {
    final root = await Directory.systemTemp.createTemp('linux-pages.');
    addTearDown(() => root.delete(recursive: true));
    final pc = LinuxPc._(await root.resolveSymbolicLinks());
    await pc.has(['bwrap', 'xdg-dbus-proxy']);
    await Directory('${pc.app}/webkit-1').create(recursive: true);
    await Link('${pc.app}/webkit').create('webkit-1');
    await Link('${pc.app}/webkit-1/bwrap').create('../page-sandbox');
    await File('${pc.app}/allow-pages.sh').create();
    await pc.sandbox(holds: true);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(LinuxWebKit.channel, (call) async {
      pc.loaded.add(call.arguments);
      if (pc.loads case final why?) {
        throw PlatformException(code: 'not-loaded', message: why);
      }
      return null;
    });
    messenger.setMockMethodCallHandler(_environments, (call) async {
      if (call.method == 'create') {
        pc.environments.add((call.arguments as Map)['settings'] as Map);
      }
      return null;
    });
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(LinuxWebKit.channel, null)
        ..setMockMethodCallHandler(_environments, null);
    });
    LinuxInAppWebViewPlatform.registerWith();
    return pc;
  }

  static const _environments = MethodChannel(
    'com.pichillilorenzo/flutter_webview_environment',
  );

  final String root;

  /// Your home folder, and the app's in it.
  String get home => '$root/home/ana';
  String get app => '$home/.local/share/ruddr-app';

  /// The folder of each WebKit the plugin was asked to load, in turn, and why
  /// it doesn't, when it doesn't.
  final loaded = <Object?>[];
  String? loads;

  /// What each environment was made with, in turn.
  final environments = <Map<Object?, Object?>>[];

  /// Puts each of [programs] in /usr/bin.
  Future<void> has(List<String> programs) async {
    for (final program in programs) {
      await File('$root/usr/bin/$program').create(recursive: true);
    }
  }

  /// Takes each of [programs] out of /usr/bin.
  Future<void> lacks(List<String> programs) async {
    for (final program in programs) {
      await File('$root/usr/bin/$program').delete();
    }
  }

  /// Whether page-sandbox starts a sandbox that [holds], as bwrap says it.
  Future<void> sandbox({required bool holds}) async {
    final program = File('$app/page-sandbox');
    await program.writeAsString(
      holds
          ? '#!/bin/sh\necho "\$@" > "$root/ran"\n'
          : '#!/bin/sh\necho "bwrap: setting up uid map: Permission denied" >&2\n'
                'exit 1\n',
    );
    await Process.run('chmod', ['755', program.path]);
  }

  /// Has the system's file at [path] hold [text].
  Future<void> says(String path, String text) async {
    final file = await File('$root$path').create(recursive: true);
    await file.writeAsString(text);
  }

  /// Has it be Ubuntu 24.04 as it comes, whose AppArmor refuses a program a
  /// sandbox.
  Future<void> asUbuntu() async {
    await has(['apt-get']);
    await says(
      '/etc/os-release',
      'PRETTY_NAME="Ubuntu 24.04.4 LTS"\nNAME="Ubuntu"\nID=ubuntu\n',
    );
    await says('/proc/sys/kernel/apparmor_restrict_unprivileged_userns', '1\n');
    await sandbox(holds: false);
  }

  /// The app's WebKit as the app starts.
  LinuxWebKit start() => LinuxWebKit(
    executable: '$app/ruddr',
    keeps: '$home/.local/state/ruddr/pages',
    home: home,
    root: root,
  );
}

/// The app's web side whose versions of a page are served at once, where
/// [FakePageWeb]'s are but under a word and at a port for each place that opens
/// one, as the app's own are (A740), with no server of its own.
class ServedPageWeb extends WebPageWeb {
  ServedPageWeb(super.backend, {super.windows, super.linux});

  final _files = FakePageWeb();

  /// The ports it serves at now, one for each place that opened a page.
  final ports = <int>{};
  var _nextPort = 41001;

  PageRoot _opens(PageRoot root) {
    final port = _nextPort++;
    ports.add(port);
    return _ServedRoot(this, root, port);
  }

  @override
  PageRoot pageRoot(PageId page) => _opens(_files.pageRoot(page));

  @override
  PageRoot fileRoot(
    ProjectId project,
    String worktree,
    String path, {
    required String? Function(int version) drawn,
  }) => _opens(_files.fileRoot(project, worktree, path, drawn: drawn));
}

class _ServedRoot implements PageRoot {
  _ServedRoot(this._web, this._root, this._port);

  final ServedPageWeb _web;
  final PageRoot _root;
  final int _port;

  @override
  Future<Uri> urlOf(int version, String file, {String address = ''}) async {
    final url = await _root.urlOf(version, file, address: address);
    return url.replace(port: _port, path: '/a-word${url.path}');
  }

  @override
  Future<void> drop() {
    _web.ports.remove(_port);
    return _root.drop();
  }
}

/// The app's WebKit as the window hears of it: refused as it [refuses] now,
/// each time it's tried, and started once it doesn't.
class FakeLinuxWebKit implements LinuxWebKit {
  FakeLinuxWebKit({this.refuses});

  /// Why a page's sandbox doesn't hold; null once it does.
  PagesRefused? refuses;

  final _refused = ValueNotifier<PagesRefused?>(null);
  final _environment = Completer<PlatformWebViewEnvironment?>();

  @override
  ValueListenable<PagesRefused?> get refused => _refused;

  @override
  Future<PlatformWebViewEnvironment?> get environment => _environment.future;

  @override
  Future<PagesRefused?> tried() async {
    // Told later, as a sandbox takes its time.
    await null;
    if (refuses == null && !_environment.isCompleted) {
      _environment.complete(null);
    }
    return _refused.value = refuses;
  }

  @override
  Future<PagesRefused?> get answer async => _refused.value ?? await tried();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
