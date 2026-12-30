import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart' show addTearDown;

import '../../decisions/support/decision_world.dart';
import '../../github/support/fake_github.dart';
import '../../github/support/pull_shapes.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../languages/support/fake_languages.dart';
import '../../support/scratch_files.dart';
import '../../team/support/team_support.dart';
import 'pull_on_github.dart' show closeReviewsOf;
import 'review_repos.dart';

/// What reads the sleds, their packages with it.
abstract interface class SledLanguage {
  Language get language;
}

/// Sled whose packages are Dart's (L725): a folder that holds pubspec.yaml is
/// one, prepared as [Languages.dart]'s are, by a stand-in `dart` that tells
/// `pub get --offline` from `pub get`, and answers in pub's own words.
final class DartPackages implements SledLanguage {
  DartPackages._(this._folder);

  static Future<DartPackages> make() async {
    final packages = DartPackages._(await newScratch('dart-packages'));
    final dart = File('${packages._folder}/dart');
    await dart.writeAsString(_dart);
    await Process.run('chmod', ['+x', dart.path]);
    return packages;
  }

  final String _folder;

  @override
  late final language = Language(
    id: 'sled',
    extensions: const ['.sled'],
    command: [
      '$_folder/dart',
      ...fakeServerCommand('$_folder/server.log', symbols: true),
    ],
    configuring: Languages.dart.configuring,
  );

  static const _dart = r'''#!/bin/sh
held=$(dirname "$0")
[ "$1" = pub ] || exec "$@"
name=$(basename "$PWD")
echo "$$" > "$held/pid-$name"
echo "$name: $*" >> "$held/ran"
if [ "$*" = 'pub get' ] && [ -e "$held/slow-$name" ]; then
  said=0
  while [ -d "$held" ] && [ ! -e "$held/ends-$name" ]; do
    if [ -e "$held/word-$((said + 1))" ]; then
      said=$((said + 1))
      echo 'Downloading rope...'
    fi
    sleep 0.02
  done
fi
if [ -e "$held/needs-$name" ]; then
  rope=$(cat "$held/needs-$name")
  if [ "$*" = 'pub get' ] && [ -e "$held/no-network" ]; then
    echo "Got socket error trying to find package rope at https://pub.dev." >&2
    exit 69
  fi
  if [ "$*" != 'pub get' ] || [ ! -e "$held/published-$rope" ]; then
    echo "Because $name depends on rope $rope which doesn't match any versions, version solving failed." >&2
    exit 1
  fi
fi
mkdir -p .dart_tool && echo '{}' > .dart_tool/package_config.json
''';

  /// Has [package] need [version] of rope, which this PC hasn't.
  void needsRope(String package, String version) =>
      File('$_folder/needs-$package').writeAsStringSync(version);

  /// Has the network give [version] of rope.
  void publishRope(String version) =>
      File('$_folder/published-$version').writeAsStringSync('');

  /// Has no site answer.
  void loseNetwork() => File('$_folder/no-network').writeAsStringSync('');

  /// Has [package]'s download go on until [endDownload], saying nothing but
  /// what [sayWord] has it say.
  void slowDownload(String package) {
    File('$_folder/slow-$package').writeAsStringSync('');
    addTearDown(() => endDownload(package));
  }

  void endDownload(String package) {
    if (Directory(_folder).existsSync()) {
      File('$_folder/ends-$package').writeAsStringSync('');
    }
  }

  var _words = 0;

  /// Has the download that goes on say one more word.
  void sayWord() => File('$_folder/word-${++_words}').writeAsStringSync('');

  /// Whether the last `dart` that ran at [package] runs still.
  bool goesOn(String package) =>
      runs(int.parse(File('$_folder/pid-$package').readAsStringSync().trim()));

  /// What its `dart` ran at [package], in order.
  List<String> ranAt(String package) => [
    for (final line in File('$_folder/ran').readAsLinesSync())
      if (line.startsWith('$package: ')) line.substring(package.length + 2),
  ];
}

/// A stopwatch in a test's hands: what it reads is how long the test let
/// [pass] since it was last reset.
final class GivenStopwatch implements Stopwatch {
  var _passed = Duration.zero;

  /// How many times it was reset, and read since the test let time [pass].
  var resets = 0;
  var _reads = 0;

  void pass(Duration time) {
    _passed += time;
    _reads = 0;
  }

  @override
  Duration get elapsed {
    _reads++;
    return _passed;
  }

  /// Waits until it's read as it stands.
  Future<void> untilRead() => until(() => _reads > 0, what: 'a look at it');

  @override
  void start() {}

  @override
  void reset() {
    _passed = Duration.zero;
    resets++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Sled with packages (S875): a folder that holds sled.yaml is one, prepared
/// by a command that writes .sled/config there, as `dart pub get` writes its
/// own, and waits to be let go before it does.
final class HeldPackages implements SledLanguage {
  HeldPackages._(this._folder);

  static Future<HeldPackages> make() async {
    final held = HeldPackages._(await newScratch('held-packages'));
    addTearDown(held.letAllGo);
    return held;
  }

  final String _folder;

  /// The language, its server the tests' own, which finds symbols by name.
  @override
  late final language = Language(
    id: 'sled',
    extensions: const ['.sled'],
    command: [
      'sh',
      '-c',
      r'exec "$@"',
      'sh',
      ...fakeServerCommand('$_folder/server.log', symbols: true),
    ],
    configuring: Configuring(
      root: 'sled.yaml',
      writes: '.sled/config',
      arguments: [
        '-c',
        r'''
held=$1
name=$(basename "$PWD")
echo "$name" >> "$held/begun"
while [ -d "$held" ] && [ ! -e "$held/go" ] && [ ! -e "$held/go-$name" ]; do
  sleep 0.02
done
if [ -e "$held/fails-$name" ]; then
  echo "no version of $name fits" >&2
  exit 65
fi
mkdir -p .sled && echo "$name" > .sled/config
''',
        'sh',
        _folder,
      ],
    ),
  );

  /// The packages whose preparing began, in the order they did.
  List<String> get begun {
    final noted = File('$_folder/begun');
    return noted.existsSync() ? noted.readAsLinesSync() : const [];
  }

  /// Waits until the preparing of [count] packages began.
  Future<void> untilBegun(int count) => until(
    () => begun.length >= count,
    what: '$count packages\' preparing begun',
  );

  /// Has the preparing of [package] fail once it's let go.
  void fail(String package) =>
      File('$_folder/fails-$package').writeAsStringSync('');

  /// Has the preparing of [package] pass from here on.
  void mend(String package) => File('$_folder/fails-$package').deleteSync();

  /// Lets [package]'s preparing go on.
  void letGo(String package) =>
      File('$_folder/go-$package').writeAsStringSync('');

  /// Lets every package's go on, those that begin later too.
  void letAllGo() {
    if (Directory(_folder).existsSync()) {
      File('$_folder/go').writeAsStringSync('');
    }
  }
}

/// The repository acme/sleds on a fake GitHub, with its packages "brakes",
/// "runners" and "skids", each a folder with its one file,
/// `<package>/lib/<package>.sled`; and its open PRs, each yours, whose code is
/// prepared by itself, a branch whose one commit changes the file of each
/// package [open]ed for it.
final class SledPulls {
  SledPulls._(
    this._builder,
    this.world,
    this.github,
    this._desk, {
    required this._repository,
    required this._bare,
    required this._shapes,
  });

  final TestSessionBuilder _builder;
  final DecisionWorld world;
  final FakeGitHub github;
  final Teammate _desk;

  /// The checkout the PRs are pushed from, the one GitHub clones, and each PR
  /// as GitHub gives it, by its number.
  final String _repository;
  final String _bare;
  final Map<int, Map<String, Object?>> _shapes;

  static const packages = ['brakes', 'runners', 'skids'];

  static const _api = '/repos/acme/sleds';

  /// The file of [package].
  static String fileOf(String package) => '$package/lib/$package.sled';

  /// Its server reads [held]'s language, and runs [git], or the one at
  /// [gitPath], when given; the PRs are [changing], each by its number with the packages it changes, read
  /// again every [pullEvery] when given. What's asked of the language waits for
  /// its package no longer than [packageWithin], which outlasts any test unless
  /// given, and how long a package's download says nothing is timed by
  /// [quietWatch], the system's unless given. Its reviews' clock is [now], else
  /// the system's.
  static Future<SledPulls> start(
    TestSessionBuilder sessionBuilder, {
    required SledLanguage held,
    required Map<int, List<String>> changing,
    HeldGit? git,
    String gitPath = 'git',
    Duration? pullEvery,
    Duration packageWithin = const Duration(hours: 1),
    Stopwatch Function() quietWatch = Stopwatch.new,
    DateTime Function()? now,
  }) async {
    final repository = await gitRepository(name: 'sleds');
    final main = await commitChanges(
      repository,
      'chore: Lay the sleds out',
      branch: 'main',
      at: '2026-12-01T08:00:00Z',
      files: {
        '.gitignore': '.sled/\n.dart_tool/\n.env\n',
        for (final package in packages) ...{
          '$package/${held.language.configuring!.root}': 'name: $package\n',
          fileOf(package): 'fn $package() {\n  return 1\n}\n',
        },
      },
    );
    final bare = await bareRepository();
    await pushTo(repository, bare, main, 'refs/heads/main');
    final gh = await FakeGh.make(token: 'gho_reviews');
    final github = await FakeGitHub.start(token: 'gho_reviews', login: 'you');
    final modified = DateTime.utc(2026, 12, 1, 9);
    final shapes = <int, Map<String, Object?>>{};
    for (final MapEntry(key: number, value: changed) in changing.entries) {
      await gitIn(repository, ['checkout', '-q', '--detach', main]);
      final head = await commitChanges(
        repository,
        'feat: Tune ${changed.join(' and ')}',
        branch: 'pull-$number',
        at: '2026-12-01T09:00:00Z',
        files: {
          for (final package in changed)
            fileOf(package): 'fn $package() {\n  return 2\n}\n',
        },
      );
      await pushTo(repository, bare, head, 'refs/pull/$number/head');
      github
        ..put(
          '$_api/pulls/$number',
          shapes[number] = {
            ...pullShape(
              repository: 'acme/sleds',
              number: number,
              title: 'Tune ${changed.join(' and ')}',
              author: 'you',
              at: DateTime.utc(2026, 12, 1, 8, 30),
              body: null,
              head: head,
              headRef: 'pull-$number',
              base: main,
              baseRef: 'main',
              cloneUrl: bare,
              association: 'OWNER',
            ),
            'commits': 1,
            'changed_files': changed.length,
          },
          modified: modified,
        )
        ..putList('$_api/pulls/$number/commits', [], modified: modified)
        ..putList('$_api/issues/$number/timeline', [], modified: modified)
        ..putList('$_api/pulls/$number/comments', [], modified: modified)
        ..putList('$_api/pulls/$number/reviews', [], modified: modified);
    }
    // Once its world's server stopped, as [pullOnGitHub]'s.
    addTearDown(
      () => closeReviewsOf(sessionBuilder, [
        for (final number in changing.keys) _urlOf(number),
      ]),
    );
    final world = await DecisionWorld.start(
      sessionBuilder,
      github: clientOf(github, gh, now: DateTime.now, log: <String>[]),
      languages: Languages([held.language]),
      pullEvery: pullEvery,
      packageWithin: packageWithin,
      quietWatch: quietWatch,
      now: now,
      git: git?.git ?? gitPath,
      gitEnvironment: git?.environment ?? const {},
    );
    return SledPulls._(
      sessionBuilder,
      world,
      github,
      await world.coordinatorOf('desk'),
      repository: repository,
      bare: bare,
      shapes: shapes,
    );
  }

  /// The last word of git's fetch of PR [number]'s code, by which a [HeldGit]
  /// holds it.
  static String fetchOf(int number) =>
      '+refs/heads/main:refs/ruddr/pull/$number/base';

  static String _urlOf(int number) =>
      'https://github.com/acme/sleds/pull/$number';

  /// Opens the review of PR [number], and gives its page's id.
  Future<int> open(int number) async {
    await world.reviews.openFor(_desk.token, _urlOf(number));
    return (await _pageOf(number)).id!;
  }

  /// Pushes a commit to PR [number] that changes the file of [package] too.
  Future<void> push(int number, String package) async {
    await gitIn(_repository, ['checkout', '-q', 'pull-$number']);
    final head = await commitChanges(
      _repository,
      'feat: Tune $package',
      branch: 'pull-$number',
      at: '2026-12-01T12:00:00Z',
      files: {fileOf(package): 'fn $package() {\n  return 3\n}\n'},
    );
    await pushTo(_repository, _bare, head, 'refs/pull/$number/head');
    final shape = _shapes[number]!;
    _put(number, {
      ...shape,
      'head': {...shape['head']! as Map<String, Object?>, 'sha': head},
    }, at: DateTime.utc(2026, 12, 1, 12));
  }

  /// Merges the first commit of PR [number], one [push]ed to since, into its
  /// base branch, main: the PR's base moves there, and its head stays.
  Future<void> mergeFirstOf(int number) async {
    final first = await gitIn(_repository, ['rev-parse', 'pull-$number~1']);
    await pushTo(_repository, _bare, first, 'refs/heads/main');
    final shape = _shapes[number]!;
    _put(number, {
      ...shape,
      'base': {...shape['base']! as Map<String, Object?>, 'sha': first},
    }, at: DateTime.utc(2026, 12, 1, 13));
  }

  /// Has GitHub give PR [number] as [shape], changed [at].
  void _put(int number, Map<String, Object?> shape, {required DateTime at}) =>
      github.put(
        '$_api/pulls/$number',
        _shapes[number] = shape,
        modified: at,
      );

  /// Merges PR [number] on GitHub, and waits until its review closed with it.
  Future<void> merge(int number) async {
    final at = DateTime.utc(2026, 12, 1, 14);
    _put(number, {
      ..._shapes[number]!,
      'state': 'closed',
      'closed_at': gitHubTime(at),
      'merged_at': gitHubTime(at),
      'merged': true,
    }, at: at);
    final page = await _pageOf(number);
    await until(
      () async =>
          (await Review.db.findFirstRow(
            _builder.build(),
            where: (t) => t.pageId.equals(page.id),
          ))?.closed !=
          null,
      what: 'the review of #$number closed',
    );
  }

  /// Your draft [text] for PR [number], on a note its agent opened on the first
  /// two lines of [package]'s file.
  Future<void> draft(
    int number,
    String text, {
    required String package,
  }) async {
    final page = await _pageOf(number);
    await world.pages.openNote(
      _desk.token,
      page.topic,
      on: '${fileOf(package)}:1-2',
      markdown: 'Should we say why?',
    );
    await world.pages.draft(_desk.token, '${page.topic}/n1', 'Say why.');
    await world.reviews.editDraft(page.id!, 'n1', text);
  }

  Future<Page> _pageOf(int number) async => (await world.pageRowsOf(
    _desk,
  )).singleWhere((page) => page.topic == 'pr-sleds-$number');

  /// Drops the review of PR [number], as its agent does.
  Future<void> drop(int number) =>
      world.pages.drop(_desk.token, topic: 'pr-sleds-$number');

  /// The server's clone of acme/sleds.
  String get clone => '${world.directory}/reviews/github.com/acme/sleds';

  /// The folder the languages read PR [number]'s code in.
  String folderOf(int number) => '$clone/.ruddr/review-pr-sleds-$number';

  /// What [open] of PR [number] tells the device that follows it, from its
  /// first word.
  Future<({int pageId, List<ReviewEvent> events})> follow(int number) async {
    final pageId = await open(number);
    final events = await world.reviewViewing(pageId, readsSteps: true);
    return (pageId: pageId, events: events);
  }

  /// Puts [who]'s comment [body] in PR [number]'s conversation.
  void comment(int number, {required String who, required String body}) =>
      github.putList('$_api/issues/$number/timeline', [
        commentedEvent(
          id: 41,
          who: who,
          at: DateTime.utc(2026, 12, 1, 10),
          body: body,
          repository: 'acme/sleds',
          number: number,
        ),
      ], modified: DateTime.utc(2026, 12, 1, 11));
}

/// Has an agent in a project of its own, "elsewhere", open the review of the
/// pull request at [url] in [world], and drop it once a device read it, until
/// the server let go of it: that device is told its state twice by then, as its
/// thread took the drop and as its bases went.
Future<void> openAndDropElsewhere(DecisionWorld world, String url) async {
  final agent = await world.coordinatorOf('elsewhere');
  await world.reviews.openFor(agent.token, url);
  final page = (await world.pageRowsOf(agent)).single;
  final events = await world.reviewViewing(page.id!);
  events.clear();
  await world.pages.drop(agent.token, topic: page.topic);
  await until(
    () =>
        events.where((event) => event.kind == ReviewEventKind.state).length >=
        2,
    what: 'the dropped review let go of',
  );
}

/// The files the snapshot among [events] shows, once it came; null before.
List<String>? filesIn(List<ReviewEvent> events) {
  for (final event in events) {
    if (event.kind == ReviewEventKind.snapshot) {
      return [for (final file in event.view!.files) file.path];
    }
  }
  return null;
}

/// How far the code last came by [events]; null before any said.
ReviewComing? comingIn(List<ReviewEvent> events) => [
  for (final event in events) ?event.coming,
].lastOrNull;
