import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/baked_changes.dart' show newestVersion;
import 'package:ruddr_client/server_lacks.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/change.dart';
import '../model/review.dart' show shortSha;
import 'reopen.dart';
import 'sent_once.dart' show askUntilAnswered;
import 'window_place.dart';

/// What the app keeps of the changes on this device: the builds it ran,
/// the first run first, whether it heard a server's changes before, and
/// the server's it heard after a start, which wait for the next; and whether
/// it still waits for its first server.
@immutable
class KeptBuilds {
  const KeptBuilds({
    this.builds = const [],
    this.heardServer = false,
    this.waiting = const [],
    this.awaitsServer = false,
  });

  final List<RanBuild> builds;

  /// Whether it heard a server's changes before: the first it hears it
  /// keeps as a first run keeps the app's, showing none.
  final bool heardServer;

  /// The files of the server's changes it heard after the app's start, as
  /// after a server install and a reconnect, which What's new shows as the
  /// app starts next.
  final List<String> waiting;

  /// Whether no server of Ruddr's answered on this device yet, since the first
  /// build ran on it (A523). What a build from before this was kept wrote
  /// doesn't say, and is taken for one whose server did.
  final bool awaitsServer;

  @override
  bool operator ==(Object other) =>
      other is KeptBuilds &&
      listEquals(other.builds, builds) &&
      other.heardServer == heardServer &&
      listEquals(other.waiting, waiting) &&
      other.awaitsServer == awaitsServer;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(builds),
    heardServer,
    Object.hashAll(waiting),
    awaitsServer,
  );

  @override
  String toString() =>
      'KeptBuilds($builds${heardServer ? ', heard the server' : ''}'
      '${waiting.isEmpty ? '' : ', waiting $waiting'}'
      '${awaitsServer ? ', awaits its server' : ''})';
}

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

  /// What's kept; none while nothing is, or what's kept can't be read as
  /// builds.
  Future<KeptBuilds> read() async {
    try {
      final kept = jsonDecode(await file.readAsString());
      if (kept case {'builds': final List<Object?> builds}) {
        return KeptBuilds(
          builds: [...builds.map(RanBuild.fromJson).nonNulls],
          heardServer: kept['heardServer'] == true,
          waiting: switch (kept['waiting']) {
            final List<Object?> files => [...files.whereType<String>()],
            _ => const [],
          },
          awaitsServer: kept['awaitsServer'] == true,
        );
      }
    } on FileSystemException {
      // None kept yet.
    } on FormatException {
      // Not builds.
    }
    return const KeptBuilds();
  }

  /// Keeps [kept], whole or not at all ([writeWhole]).
  Future<void> write(KeptBuilds kept) => writeWhole(
    file,
    jsonEncode({
      'builds': [for (final build in kept.builds) build.toJson()],
      if (kept.heardServer) 'heardServer': true,
      if (kept.waiting.isNotEmpty) 'waiting': kept.waiting,
      if (kept.awaitsServer) 'awaitsServer': true,
    }),
  );
}

/// Where What's new stands in a run of the build, which opens by itself once
/// at most (L437): due once the start or the server's first answer brings
/// news, open once it rose, done once it closed. A Home or a rail built again
/// finds it open or done, and opens nothing.
enum WhatsNewStage {
  /// No news opened it.
  none,

  /// News wait for it to open by itself.
  due,

  /// It opened by itself, and stands open.
  open,

  /// It showed this start's news.
  done,
}

/// What the app knows of its changes (design page 13): its own build's as
/// it started, those this device ran, and the server's as it heard them;
/// and what of them What's new shows, once.
@immutable
class KnownChanges {
  const KnownChanges({
    this.build = '',
    this.releases = const [],
    this.own = const [],
    this.ran = const [],
    this.news = const [],
    this.heardServer = false,
    this.waiting = const [],
    this.answered = false,
    this.serverBuild = '',
    this.serverBuildNumber,
    this.serverVersion,
    this.server = const [],
    this.newsHeard = 0,
    this.whatsNew = WhatsNewStage.none,
    this.awaitsServer = false,
  });

  /// A build that knows no changes: one of your own, or one without its
  /// asset.
  static const none = KnownChanges();

  /// The build running, as its install names it; empty for one of yours.
  final String build;

  /// The releases the running build carries, the newest first, down to the
  /// first, each whatever it has for this device; none for an install of
  /// the owner's. What the build carries says which of the two it is
  /// ([Change.release]), never what its version looks like.
  final List<Release> releases;

  /// The version of the release running, the newest its build carries; null
  /// for an install of the owner's.
  String? get release => releases.firstOrNull?.version;

  /// The changes the running build carries that ship on this platform,
  /// newest landing first; a release's, its releases the newest first, each
  /// as this device shows it ([changesHere]).
  final List<Change> own;

  /// The builds this device ran, the first run first, the running one's
  /// among them.
  final List<RanBuild> ran;

  /// What What's new shows: what the running build brought that this
  /// device hadn't shown, when it is new to it, and what the server's first
  /// answer after the start brings: what it runs that the device hears of
  /// for the first time, and what waited from after the last start.
  final List<Change> news;

  /// Whether the device heard a server's changes before ([KeptBuilds]).
  final bool heardServer;

  /// The files of the server's changes heard after a start, which wait for
  /// the next ([KeptBuilds.waiting]).
  final List<String> waiting;

  /// Whether the server answered since the app started, as it does once,
  /// with what it runs or with nothing, as an older server: what a later
  /// answer brings waits for the next start.
  final bool answered;

  /// The build the server runs, as it said last; empty before it said, or
  /// for a server that can't.
  final String serverBuild;

  /// The number of the build the server runs, as it said last (S282);
  /// none before it said, or for a server from before it was baked.
  final int? serverBuildNumber;

  /// The version of the build the server runs, as it said last, the one a
  /// report of an agent's answer goes with (S581); from a server that
  /// doesn't say it, the newest its changes are in, as What's new names a
  /// build. None before it said, and for a build whose changes name none, as
  /// one from a checkout.
  final String? serverVersion;

  /// The changes the server runs that show on this platform, as it said
  /// last, each the server's.
  final List<Change> server;

  /// How many times the server brought news that opens What's new: once
  /// at most, with its first answer after the start, while What's new
  /// hadn't opened by itself ([whatsNew]).
  final int newsHeard;

  /// Where What's new stands in this run of the build: it opens by itself
  /// once at most, as the start or the server's first answer brings news
  /// (L437).
  final WhatsNewStage whatsNew;

  /// Whether no server of Ruddr's has answered on this device yet, as what it
  /// keeps tells (A523; startup.md, *The first minutes*): until one does,
  /// every start opens on the first minutes, which the start's own steps,
  /// the list and the foot read here alike. A build that knows no changes
  /// can't tell, and awaits none.
  final bool awaitsServer;

  /// The asset a build carries, which `bake --for app` writes.
  static const asset = 'assets/changes.json';

  /// Reads them as the app starts as [build], from its [asset] and what's
  /// kept in [kept] on this device, at [now] on [platform]: a build new to
  /// it keeps when it first ran and the files of its entries the device
  /// hadn't shown, which What's new shows; a first run keeps them all,
  /// showing nothing. A build of your own, or one without its asset, knows
  /// none and keeps nothing. One that [keeps] nothing, as a Mac's Ruddr that
  /// offers to install itself, starts as a first run does and writes
  /// nothing, but still tells whether a server answered here before
  /// ([awaitsServer]; L561).
  static Future<KnownChanges> load({
    required String build,
    required Future<String?> Function() asset,
    required BuildsFile? kept,
    required DateTime now,
    required TargetPlatform platform,
    bool keeps = true,
  }) async {
    if (build.isEmpty) return none;
    final baked = changesIn(await asset() ?? '');
    if (baked.isEmpty) return none;
    final own = changesHere(baked, platform);
    final releases = releasesIn(baked);
    final here = await kept?.read() ?? const KeptBuilds();
    final awaitsServer = here.builds.isEmpty || here.awaitsServer;
    final read = keeps ? here : const KeptBuilds();
    final ran = read.builds;
    if (ran.any((each) => each.build == build)) {
      return KnownChanges(
        build: build,
        releases: releases,
        own: own,
        ran: ran,
        heardServer: read.heardServer,
        waiting: read.waiting,
        awaitsServer: awaitsServer,
      );
    }
    final shown = {for (final each in ran) ...each.files};
    final news = ran.isEmpty
        ? const <Change>[]
        : [...own.where((c) => !shown.contains(c.file))];
    final brought = ran.isEmpty ? own : news;
    final known = KnownChanges(
      build: build,
      awaitsServer: awaitsServer,
      releases: releases,
      own: own,
      ran: [
        ...ran,
        RanBuild(
          build: build,
          firstRan: now,
          files: [
            ...{for (final change in brought) change.file},
          ],
        ),
      ],
      news: news,
      heardServer: read.heardServer,
      waiting: read.waiting,
    );
    if (keeps) await known.keepIn(kept);
    return known;
  }

  /// Keeps the builds ran in [kept]; unkept, they show again next time.
  Future<void> keepIn(BuildsFile? kept) async {
    try {
      await kept?.write(
        KeptBuilds(
          builds: ran,
          heardServer: heardServer,
          waiting: waiting,
          awaitsServer: awaitsServer,
        ),
      );
    } on FileSystemException {
      // Unkept, it shows them again next time.
    }
  }

  /// These as the server said [said]: what it runs that the device hears
  /// of for the first time joins the running build's node, which Changes
  /// lists at once. Its first answer after the start counts as the start:
  /// that, and what waited from after the last start, joins What's new; a
  /// later answer's, as after a server install and a reconnect, waits for
  /// the next start, keeping What's new out of the way mid-work, as a first
  /// answer's does once What's new has shown this start's news. The first
  /// time the device hears a server, all it runs joins the first build's
  /// node instead, as a first run's, showing none. A build that knows no
  /// changes keeps nothing of it, and neither does a release, whose lines
  /// and rest are the whole of Ruddr's ([release]).
  KnownChanges heard(ServerChanges said) {
    final listed = _with(
      serverBuild: said.build,
      serverBuildNumber: (said.buildNumber,),
      serverVersion: (
        said.version ??
            newestVersion([for (final change in said.changes) ?change.version]),
      ),
      server: said.changes,
      answered: true,
      awaitsServer: false,
    );
    if (release != null) return listed;
    final running = ran.indexWhere((each) => each.build == build);
    if (running < 0 || said.build.isEmpty) return listed;
    final known = {for (final each in ran) ...each.files};
    final fresh = {
      for (final change in said.changes)
        if (!known.contains(change.file)) change.file: change,
    };
    if (!heardServer) {
      return listed._with(
        ran: [ran.first.bringing(fresh.keys), ...ran.skip(1)],
        heardServer: true,
      );
    }
    final brought = fresh.isEmpty
        ? ran
        : [
            for (final (index, each) in ran.indexed)
              index == running ? each.bringing(fresh.keys) : each,
          ];
    if (answered) {
      if (fresh.isEmpty) return listed;
      return listed._with(ran: brought, waiting: [...waiting, ...fresh.keys]);
    }
    final waited = {...waiting};
    final shows = [
      ...said.changes.where((c) => waited.contains(c.file)),
      ...fresh.values,
    ];
    if (shows.isEmpty) return listed._with(ran: brought, waiting: const []);
    return switch (whatsNew) {
      // What's new showed this start's news: these wait for the next.
      WhatsNewStage.done => listed._with(
        ran: brought,
        waiting: [
          ...{for (final change in shows) change.file},
        ],
      ),
      // Nothing opened it yet: these open it.
      WhatsNewStage.none => listed._with(
        ran: brought,
        waiting: const [],
        news: [...news, ...shows],
        newsHeard: newsHeard + 1,
        whatsNew: WhatsNewStage.due,
      ),
      // It opens, or stands open, with these among its news.
      WhatsNewStage.due || WhatsNewStage.open => listed._with(
        ran: brought,
        waiting: const [],
        news: [...news, ...shows],
      ),
    };
  }

  /// These once the server answered without saying what it runs, as an
  /// older server does: what a later answer brings waits for the next
  /// start, as any later answer's.
  KnownChanges unsaid() => _with(answered: true, awaitsServer: false);

  /// These as the app starts with them: what the build brought that the
  /// device hadn't shown makes What's new due.
  KnownChanges started() =>
      news.isEmpty ? this : _with(whatsNew: WhatsNewStage.due);

  /// These once What's new opened by itself, while it was due.
  KnownChanges opening() => whatsNew == WhatsNewStage.due
      ? _with(whatsNew: WhatsNewStage.open)
      : this;

  /// These once What's new showed its news, which it shows no more, nor
  /// opens by itself for again this start.
  KnownChanges shown() => _with(
    news: const [],
    whatsNew: whatsNew == WhatsNewStage.none ? null : WhatsNewStage.done,
  );

  KnownChanges _with({
    List<RanBuild>? ran,
    List<Change>? news,
    bool? heardServer,
    List<String>? waiting,
    bool? answered,
    String? serverBuild,
    (int?,)? serverBuildNumber,
    (String?,)? serverVersion,
    List<Change>? server,
    int? newsHeard,
    WhatsNewStage? whatsNew,
    bool? awaitsServer,
  }) => KnownChanges(
    build: build,
    releases: releases,
    own: own,
    ran: ran ?? this.ran,
    news: news ?? this.news,
    heardServer: heardServer ?? this.heardServer,
    waiting: waiting ?? this.waiting,
    answered: answered ?? this.answered,
    serverBuild: serverBuild ?? this.serverBuild,
    serverBuildNumber: serverBuildNumber == null
        ? this.serverBuildNumber
        : serverBuildNumber.$1,
    serverVersion: serverVersion == null
        ? this.serverVersion
        : serverVersion.$1,
    server: server ?? this.server,
    newsHeard: newsHeard ?? this.newsHeard,
    whatsNew: whatsNew ?? this.whatsNew,
    awaitsServer: awaitsServer ?? this.awaitsServer,
  );

  /// Every change known, newest landing first: the running build's own,
  /// and the server's, each file with all its entries once, as the
  /// server's when both carry it.
  List<Change> get entries {
    final carried = {for (final change in server) change.file};
    final servers = <String, List<Change>>{};
    for (final change in server) {
      (servers[change.file] ??= []).add(change);
    }
    return byLanding([
      for (final change in own)
        if (!carried.contains(change.file))
          change
        else
          ...?servers.remove(change.file),
      for (final changes in servers.values) ...changes,
    ]);
  }

  /// The timeline of Changes: a node for each build this device ran that
  /// brought an entry, the newest first, with what it brought, by kind,
  /// and its name ([nameOf]). A release's has a node for each release,
  /// whatever this device ran (changelog.md, *Releases*).
  List<ChangeNode> get nodes {
    if (releases.isNotEmpty) return _releases();
    final all = entries;
    return [
      for (final each in ran.reversed)
        if (byKind(all.where((c) => each.files.contains(c.file)))
            case final changes when changes.isNotEmpty)
          ChangeNode(
            build: each.build,
            firstRan: each.firstRan,
            running: each.build == build,
            changes: changes,
            name: nameOf(changes, all),
          ),
    ];
  }

  /// A node for each release the build carries, the newest first, whose
  /// running one is filled: one with nothing for this device has its name
  /// and its day alone.
  List<ChangeNode> _releases() {
    final held = <String?, List<Change>>{};
    for (final change in own) {
      (held[change.version] ??= []).add(change);
    }
    return [
      for (final (:version, :at) in releases)
        ChangeNode.release(
          version: version,
          at: at,
          running: version == release,
          changes: [
            ...?held[version]?.where((c) => c.release == ReleasePart.line),
          ],
          rest: [
            ...?held[version]?.where((c) => c.release == ReleasePart.rest),
          ],
        ),
    ];
  }

  /// The name of a node that brought [changes], of [all] the device knows
  /// (L282; changelog.md, *Every install is a version*): the newest version
  /// they're in, or with one pending, Since the newest version of [all];
  /// null while none carries a version, as builds before versions baked
  /// them, which name their node by when it first ran.
  static String? nameOf(List<Change> changes, List<Change> all) {
    final last = newestVersion([for (final change in all) ?change.version]);
    if (last == null) return null;
    if (changes.any((change) => change.version == null)) return 'Since $last';
    return newestVersion([for (final change in changes) change.version!]);
  }

  /// What's new's nodes: the running build's, with its news, or each
  /// release that is new to this device, the newest first, whole.
  List<ChangeNode> get newsNodes {
    if (release == null) return [?newsNode];
    final fresh = {for (final change in news) change.version};
    return [...nodes.where((node) => fresh.contains(node.name))];
  }

  /// What's new's node on an install: the running build's, with its news.
  ChangeNode? get newsNode {
    final files = {for (final change in news) change.file};
    final all = entries;
    final changes = byKind(all.where((c) => files.contains(c.file)));
    return switch (ran.where((each) => each.build == build)) {
      final running when running.isNotEmpty && files.isNotEmpty => ChangeNode(
        build: build,
        firstRan: running.first.firstRan,
        running: true,
        changes: changes,
        name: nameOf(changes, all),
      ),
      _ => null,
    };
  }

  /// The commit the server runs, as short as git's; empty while unknown.
  String get serverCommit => shortSha(serverBuild);

  /// What Changes' head says the server runs: its commit on an install, and
  /// on a release its version, once it isn't the app's; null with nothing
  /// to say.
  String? get serverRuns => release == null
      ? (serverCommit.isEmpty ? null : serverCommit)
      : (serverVersion == release ? null : serverVersion);
}

extension on RanBuild {
  /// It as bringing [files] too.
  RanBuild bringing(Iterable<String> files) => RanBuild(
    build: build,
    firstRan: firstRan,
    files: [
      ...{...this.files, ...files},
    ],
  );
}

/// A node on the changes' timeline: a build this device ran, its name and
/// the changes it brought, in the order its list shows them; or a release
/// ([ChangeNode.release]), its own lines and the rest it folds.
@immutable
class ChangeNode {
  /// The node of [build], one this device first ran at [firstRan].
  const ChangeNode({
    required this.build,
    required DateTime firstRan,
    required this.running,
    required this.changes,
    this.name,
  }) : at = firstRan,
       release = false,
       rest = const [];

  /// The node of the release [version], which went out on the day of [at].
  const ChangeNode.release({
    required String version,
    required this.at,
    required this.running,
    required this.changes,
    required this.rest,
  }) : name = version,
       build = '',
       release = true;

  /// The commit of a build; empty for a release, which its [name] alone
  /// names.
  final String build;

  /// When a build first ran here, or the day a release went out; null for a
  /// release whose build doesn't say.
  final DateTime? at;

  /// Its version, as `0.2.0`, or Since the last one for what's pending
  /// ([KnownChanges.nameOf]); null for a build before versions, named by
  /// when it first ran.
  final String? name;

  /// Whether it is the build running, whose node is filled.
  final bool running;

  /// Whether it is a release, rather than a build of the owner's.
  final bool release;

  /// What it lists: what a build brought, or a release's own lines.
  final List<Change> changes;

  /// The rest of a release, folded under its lines; none for a build.
  final List<Change> rest;

  /// What tells it from the others on its timeline.
  String get id => release ? name! : build;

  /// Its commit, as short as git's; empty for a release.
  String get commit => shortSha(build);
}

/// The version the install stamped the running build with, which it names
/// with `--dart-define=RUDDR_VERSION=<version>` beside `RUDDR_BUILD`: the
/// newest in `CHANGELOG.md` at the commit it built, as its `--build-name`
/// (changelog.md, *Every install is a version*). Empty for a build of your
/// own, or one an install made before it named its version.
final installedVersionProvider = Provider<String>(
  (ref) => const String.fromEnvironment('RUDDR_VERSION'),
);

/// The number of the running build, which the install names with
/// `--dart-define=RUDDR_BUILD_NUMBER=<count>` beside `RUDDR_VERSION`: the
/// count it gives `--build-number`, which orders builds as the server's
/// number does (S282). None for a build of your own, or one an install made
/// before it named its number (A338).
final installedBuildNumberProvider = Provider<int?>(
  (ref) => int.tryParse(const String.fromEnvironment('RUDDR_BUILD_NUMBER')),
);

/// What the app knows of its changes as its launch holds them, outside its
/// roots (A387): each root's [changesProvider] starts from it as it stands
/// and writes each change back to it, so that a root made after the launch,
/// as the phone's pairing or its reset makes one, never brings back What's
/// new you closed. None where the app's one root starts from
/// [changesAtStartProvider].
final changesHeldProvider = Provider<ValueNotifier<KnownChanges>?>(
  (ref) => null,
);

/// What the app knew of its changes as it started, which `main` reads before
/// the first frame, so What's new is there as the window shows.
final changesAtStartProvider = Provider<KnownChanges>(
  (ref) => KnownChanges.none,
);

/// Where the app keeps the builds it ran on this device, which `main` sets;
/// none keeps nothing.
final buildsFileProvider = Provider<BuildsFile?>((ref) => null);

/// Reads the asset the running build carries from [bundle]; null without
/// one, as a build of your own.
Future<String?> Function() changesAsset(AssetBundle bundle) => () async {
  try {
    return await bundle.loadString(KnownChanges.asset, cache: false);
  } catch (_) {
    return null;
  }
};

/// What the app knows of its changes now: what it knew as it started, and
/// what the server runs, which it asks each time it reaches the server
/// (S90, `changes.list`).
final changesProvider = NotifierProvider<ChangesKnown, KnownChanges>(
  ChangesKnown.new,
);

class ChangesKnown extends Notifier<KnownChanges> {
  /// Whether the server was reached since the app started.
  var _reached = false;

  @override
  KnownChanges build() {
    // The first list of chats is the server reached; each it lists all
    // again after a dropped connection, the server reached again, as after
    // it was installed anew.
    ref.listen(chatsProvider, (_, chats) {
      final listed = chats.value;
      // The chats as the phone kept them are no word of the server's (A619).
      if (listed == null || !ref.read(serverToldProvider(KeptList.chats))) {
        return;
      }
      if (_reached && !(listed is ChatListing && listed.resync)) return;
      _reached = true;
      unawaited(_ask());
    }, fireImmediately: true);
    ref.onDispose(_endAsk);
    // Each change goes to what the launch holds, which the next root
    // starts from.
    final held = ref.read(changesHeldProvider);
    if (held != null) listenSelf((_, now) => held.value = now);
    return held?.value ?? ref.read(changesAtStartProvider).started();
  }

  /// Its asks of what the server runs (SPEC §12.5): only the newest lands,
  /// so that one asked before a reconnect never takes the place of what
  /// the server runs since.
  final _asks = KeyedReads<Symbol>();

  /// What ends the ask on its way: the next one, or the window's end.
  Completer<void>? _asking;

  void _endAsk() {
    _asking?.complete();
    _asking = null;
  }

  /// Asks what the server runs, and takes it in. Only a server that says that
  /// it lacks changes.list is older than it: the app's own stand alone then,
  /// and what a later one says, as once it's installed anew, waits for the
  /// next start. An ask lost on its way says nothing of the server, and goes
  /// again once it's reached (A785).
  Future<void> _ask() async {
    _endAsk();
    final ended = _asking = Completer<void>();
    final ask = _asks.begin(#runs);
    final backend = ref.read(backendProvider);
    await askUntilAnswered(
      backend.reach,
      () async {
        KnownChanges now;
        try {
          final said = await backend.serverChanges();
          if (!ref.mounted || !ask.lands) return;
          now = state.heard(said.on(defaultTargetPlatform));
        } on ServerLacks {
          if (!ref.mounted || !ask.lands) return;
          now = state.unsaid();
        }
        await _take(now);
      },
      ended: ended.future,
      again: () => true,
    );
  }

  /// Takes [now], what the server's answer makes of these, and keeps it where
  /// what's kept changed.
  Future<void> _take(KnownChanges now) async {
    final before = state;
    state = now;
    if (!identical(now.ran, before.ran) ||
        now.heardServer != before.heardServer ||
        !identical(now.waiting, before.waiting) ||
        now.awaitsServer != before.awaitsServer) {
      await now.keepIn(ref.read(buildsFileProvider));
    }
  }

  /// What's new opened, by itself while it was due ([WhatsNewStage]).
  void opening() => state = state.opening();

  /// What's new showed its news, never to show them again, and opens by
  /// itself no more this start.
  void shown() {
    final shown = state.shown();
    if (shown.whatsNew != state.whatsNew || state.news.isNotEmpty) {
      state = shown;
    }
  }
}

/// The version a golden Reopen brings, for its tip to name when it has no
/// change to list; null while no other build is installed, or for one that
/// can't be told.
final reopenVersionProvider = FutureProvider<String?>((ref) async {
  // Asked again for each build.
  ref.watch(installedBuildProvider);
  if (!ref.watch(newBuildProvider)) return null;
  return ref.watch(installProvider)?.version();
});

/// What a golden Reopen brings: the changes of the build installed, as its
/// own asset beside its `ruddr.build` lists them, that the running build
/// doesn't carry and that this device shows, by kind; of a release's build,
/// each release the running one doesn't carry, whole, the newest first.
/// None while no other build is installed.
final reopenBringsProvider = FutureProvider<List<Change>>((ref) async {
  final install = ref.watch(installProvider);
  final installed = ref.watch(installedBuildProvider).value;
  if (install == null || installed == null || !ref.watch(newBuildProvider)) {
    return const [];
  }
  final own = {
    for (final change in ref.watch(changesAtStartProvider).own) change.file,
  };
  final installs = changesHere(await install.changes(), defaultTargetPlatform);
  if (installs.firstOrNull?.release != null) {
    final fresh = {
      for (final change in installs)
        if (!own.contains(change.file)) change.version,
    };
    return [...installs.where((change) => fresh.contains(change.version))];
  }
  return byKind(installs.where((change) => !own.contains(change.file)));
});
