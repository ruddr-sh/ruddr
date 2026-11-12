import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/change.dart';
import 'reopen.dart';
import 'window_place.dart';

/// The file the app keeps the builds it ran on this device in, beside its
/// other settings ([keptFileHere]).
class BuildsFile {
  BuildsFile(this.file);

  final File file;

  /// `builds.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static BuildsFile? here() => switch (keptFileHere('builds.json')) {
    final file? => BuildsFile(file),
    null => null,
  };

  /// The builds kept, the first run first; none while none are, or what's
  /// kept can't be read as them.
  Future<List<RanBuild>> read() async {
    try {
      if (jsonDecode(await file.readAsString()) case {
        'builds': final List<Object?> builds,
      }) {
        return [...builds.map(RanBuild.fromJson).nonNulls];
      }
    } on FileSystemException {
      // None kept yet.
    } on FormatException {
      // Not builds.
    }
    return const [];
  }

  /// Keeps [builds], whole or not at all ([writeWhole]).
  Future<void> write(List<RanBuild> builds) => writeWhole(
    file,
    jsonEncode({
      'builds': [for (final build in builds) build.toJson()],
    }),
  );
}

/// What the app knows of its changes as it starts (design page 13): its own
/// build's, those this device ran, and what of them What's new shows, once.
@immutable
class ChangesAtStart {
  const ChangesAtStart({
    this.build = '',
    this.own = const [],
    this.ran = const [],
    this.news = const [],
  });

  /// A build that knows no changes: one of your own, or one without its
  /// asset.
  static const none = ChangesAtStart();

  /// The build running, as its install names it; empty for one of yours.
  final String build;

  /// The changes the running build carries that ship on this platform,
  /// newest landing first.
  final List<Change> own;

  /// The builds this device ran, the first run first, the running one's
  /// among them.
  final List<RanBuild> ran;

  /// What What's new shows as the app starts: what the running build
  /// brought that this device hadn't shown, when it is new to it.
  final List<Change> news;

  /// The asset a build carries, which `bake --for app` writes.
  static const asset = 'assets/changes.json';

  /// Reads them as the app starts as [build], from its [asset] and the
  /// builds kept in [kept] on this device, at [now] on [platform]: a build
  /// new to it keeps when it first ran and the files of its entries the
  /// device hadn't shown, which What's new shows; a first run keeps them
  /// all, showing nothing. A build of your own, or one without its asset,
  /// knows none and keeps nothing.
  static Future<ChangesAtStart> load({
    required String build,
    required Future<String?> Function() asset,
    required BuildsFile? kept,
    required DateTime now,
    required TargetPlatform platform,
  }) async {
    if (build.isEmpty) return none;
    final own = [
      ...changesIn(await asset() ?? '').where((c) => c.shipsOn(platform)),
    ];
    if (own.isEmpty) return none;
    final ran = await kept?.read() ?? const <RanBuild>[];
    if (ran.any((each) => each.build == build)) {
      return ChangesAtStart(build: build, own: own, ran: ran);
    }
    final shown = {for (final each in ran) ...each.files};
    final news = ran.isEmpty
        ? const <Change>[]
        : [...own.where((c) => !shown.contains(c.file))];
    final brought = ran.isEmpty ? own : news;
    final builds = [
      ...ran,
      RanBuild(
        build: build,
        firstRan: now,
        files: [
          ...{for (final change in brought) change.file},
        ],
      ),
    ];
    try {
      await kept?.write(builds);
    } on FileSystemException {
      // Unkept, it shows them again next time.
    }
    return ChangesAtStart(build: build, own: own, ran: builds, news: news);
  }

  /// The timeline of Changes: a node for each build this device ran that
  /// brought an entry, the newest first, with what it brought, by kind.
  List<ChangeNode> get nodes => [
    for (final each in ran.reversed)
      if (byKind(own.where((c) => each.files.contains(c.file)))
          case final changes when changes.isNotEmpty)
        ChangeNode(
          build: each.build,
          firstRan: each.firstRan,
          running: each.build == build,
          changes: changes,
        ),
  ];

  /// What's new's node: the running build's, with what it brought that
  /// this device hadn't shown.
  ChangeNode? get newsNode =>
      switch (ran.where((each) => each.build == build)) {
        final running when running.isNotEmpty && news.isNotEmpty => ChangeNode(
          build: build,
          firstRan: running.first.firstRan,
          running: true,
          changes: byKind(news),
        ),
        _ => null,
      };
}

/// A build on the changes' timeline, and the changes it brought, in the
/// order its list shows them.
@immutable
class ChangeNode {
  const ChangeNode({
    required this.build,
    required this.firstRan,
    required this.running,
    required this.changes,
  });

  final String build;
  final DateTime firstRan;

  /// Whether it is the build running, whose node is filled.
  final bool running;

  final List<Change> changes;

  /// Its commit, as short as git's.
  String get commit => build.length > 7 ? build.substring(0, 7) : build;
}

/// What the app knew of its changes as it started, which `main` reads before
/// the first frame, so What's new is there as the window shows.
final changesAtStartProvider = Provider<ChangesAtStart>(
  (ref) => ChangesAtStart.none,
);

/// Reads the asset the running build carries from [bundle]; null without
/// one, as a build of your own.
Future<String?> Function() changesAsset(AssetBundle bundle) => () async {
  try {
    return await bundle.loadString(ChangesAtStart.asset, cache: false);
  } catch (_) {
    return null;
  }
};

/// Whether What's new waits to open: once, as the app starts with what its
/// build brought, until it shows.
final whatsNewWaitsProvider = NotifierProvider<WhatsNewWaits, bool>(
  WhatsNewWaits.new,
);

class WhatsNewWaits extends Notifier<bool> {
  @override
  bool build() => ref.read(changesAtStartProvider).newsNode != null;

  /// It has shown, never to wait again.
  void shown() => state = false;
}

/// What a golden Reopen brings: the changes of the build installed, as its
/// own asset beside its `ruddr.build` lists them, that the running build
/// doesn't carry and that ship on [platform], by kind. None while no other
/// build is installed.
final reopenBringsProvider = FutureProvider<List<Change>>((ref) async {
  final install = ref.watch(installProvider);
  final installed = ref.watch(installedBuildProvider).value;
  if (install == null || installed == null || !ref.watch(newBuildProvider)) {
    return const [];
  }
  final own = {
    for (final change in ref.watch(changesAtStartProvider).own) change.file,
  };
  final platform = defaultTargetPlatform;
  final brings = await install.changes();
  return byKind(
    brings.where((c) => c.shipsOn(platform) && !own.contains(c.file)),
  );
});

/// The phone's Changes screen, while it shows: null while it doesn't, else
/// where it rose from, as a fraction of the screen down from its top, when
/// it rose from What's new's sheet, or null in [ChangesScreenShows.from]
/// when it came from Home's ⋮.
final changesScreenProvider =
    NotifierProvider<ChangesScreenOpen, ChangesScreenShows?>(
      ChangesScreenOpen.new,
    );

@immutable
class ChangesScreenShows {
  const ChangesScreenShows({this.from, this.onRisen});

  /// Where it rose from, down from the screen's top as a fraction of its
  /// height, or null for one that slides in from the right.
  final double? from;

  /// What it does once it has risen, as closing the sheet it rose from,
  /// which it covers then.
  final VoidCallback? onRisen;
}

class ChangesScreenOpen extends Notifier<ChangesScreenShows?> {
  @override
  ChangesScreenShows? build() => null;

  /// Shows it, rising from [from] when given, and doing [onRisen] once it
  /// has.
  void open({double? from, VoidCallback? onRisen}) =>
      state = ChangesScreenShows(from: from, onRisen: onRisen);

  void close() => state = null;
}
