import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'process_end.dart';
import 'process_tree.dart';
import 'said_duration.dart' show limitWords;
import 'starts/starts.dart';

/// The one way the server runs git (S895), whichever part of it asks: the
/// lands, the reviews and their worktrees, the members' worktrees, the
/// projects and their renames, and the decisions.
///
/// Each run is [git]'s, started by [starts], with these settings:
/// - it never asks at a terminal, which a server has none of
///   (`GIT_TERMINAL_PROMPT`); a program of yours that asks for a password in a
///   window, or gives it from a wallet, stays as you set it;
/// - it takes no optional lock, so no read of its holds back a git of yours
///   (`GIT_OPTIONAL_LOCKS`);
/// - it prints paths as written, no letter escaped (`core.quotePath`).
///
/// And each ends: what stays on this computer ([run]) within [staysWithin],
/// what goes out ([goesOut]) once nothing came of it for [quietWithin], and
/// what its reader takes as it comes ([start]) with its reader. One that ran
/// out is ended with all it started: git leaves a program that asks for a
/// password there, its window too, when it's ended alone.
///
/// Where one must differ, a parameter says why: `runsYourPrograms`,
/// `pathsAsYours`.
final class GitRuns {
  GitRuns({
    this.git = 'git',
    this.environment,
    Starts? starts,
    UnansweredRemotes? unanswered,
    this.staysWithin = staysHere,
    this.quietWithin = const Duration(minutes: 2),
    this.pushesWithin = const Duration(minutes: 30),
  }) : starts = starts ?? Starts.here,
       unanswered = unanswered ?? UnansweredRemotes.here;

  /// The git to run.
  final String git;

  /// What git's environment adds to the server's, such as a test's scratch
  /// configuration.
  final Map<String, String>? environment;

  /// What starts its runs (S546): the server's own spawner unless given.
  final Starts starts;

  /// The remotes it asks no more by itself.
  final UnansweredRemotes unanswered;

  /// How long a run that stays on this computer may take.
  final Duration staysWithin;

  /// [staysWithin], unless it's told another.
  static const staysHere = Duration(minutes: 5);

  /// How long a run that goes out may say nothing: git tells its progress as it
  /// fetches, so a slow one goes on.
  final Duration quietWithin;

  /// How long a push may take: your `pre-push` hook runs in it, and git doesn't
  /// tell whether it waits for that or for its remote.
  final Duration pushesWithin;

  /// What git prints, as UTF-8, a malformed byte read as U+FFFD.
  static const text = Utf8Codec(allowMalformed: true);

  /// Runs git with [args] in [folder], a repository's git folder itself with
  /// [isGitDir], or in none for null: how it ended, and what it printed,
  /// decoded by [stdoutEncoding], as bytes for null, or, with [into], in that
  /// file, none of it by the server's loop (S835). [adding] joins its
  /// environment, and [input] is what it reads.
  ///
  /// With [runsYourPrograms], as a commit runs your hooks and a checkout your
  /// filters, it takes as long as they do, and they find your own settings.
  /// With [pathsAsYours], its paths are as your git writes them, as those of a
  /// patch that's kept or compared with a member's own.
  ///
  /// Throws [GitStopped] once [stop] completes before it ends, and
  /// [ProcessException] when it can't run, or took more than [staysWithin]:
  /// never an exit, which would read as git's own no.
  Future<ProcessResult> run(
    String? folder,
    List<String> args, {
    bool isGitDir = false,
    Map<String, String>? adding,
    Stream<List<int>>? input,
    String? into,
    Future<void>? stop,
    Encoding? stdoutEncoding = text,
    bool runsYourPrograms = false,
    bool pathsAsYours = false,
  }) {
    final own = _argumentsOf(folder, args, isGitDir: isGitDir);
    final (program, arguments) = into == null
        ? (git, own)
        : ('sh', ['-c', r'exec "$@" >"$0"', into, git, ...own]);
    final ended = Completer<ProcessResult>();
    unawaited(
      starts
          .run(
            program,
            arguments,
            environment: _settings(
              adding,
              runsYourPrograms: runsYourPrograms,
              pathsAsYours: pathsAsYours,
            ),
            stdoutEncoding: stdoutEncoding,
            stderrEncoding: text,
            input: input,
            within: runsYourPrograms ? null : staysWithin,
            began: (process) => unawaited(
              stop?.then((_) {
                if (ended.isCompleted) return;
                ended.completeError(GitStopped('git ${verbOf(args)}: stopped'));
                unawaited(endProcess(process));
              }),
            ),
          )
          .then(
            (result) {
              if (!ended.isCompleted) ended.complete(result);
            },
            onError: (Object error, StackTrace stack) {
              if (!ended.isCompleted) ended.completeError(error, stack);
            },
          ),
    );
    return ended.future;
  }

  /// Runs git with [args], which ask [remote], a remote of [folder]'s
  /// repository, or an address: how it ended, and what it printed, but for its
  /// progress, which a fetch run with `--progress` tells. Each line of its
  /// stderr is told [said] as it comes.
  ///
  /// It's ended once nothing came of it for [quietWithin], but while git checks
  /// here what it fetched, which it does with no word; a push, which
  /// [runsYourPrograms], as your `pre-push` hook runs in it, once it took
  /// [pushesWithin], or waits for a password by then. It failed then, its words
  /// saying which, as one that didn't reach its remote does. A remote whose
  /// password nobody gave is asked no more by itself: what asks it next fails
  /// at once, until [UnansweredRemotes.askAgain].
  ///
  /// Throws [ProcessException] when it can't start.
  Future<ProcessResult> goesOut(
    String folder,
    List<String> args, {
    required String remote,
    bool runsYourPrograms = false,
    void Function(String line)? said,
  }) async {
    if (unanswered.isNotEmpty) {
      final host = UnansweredRemotes.hostOf(await _addressOf(folder, remote));
      if (unanswered.holds(host)) {
        return _failed(
          'nobody gave the password for $host when it was asked for, so it '
          'isn\'t asked for again until you try again',
        );
      }
    }
    final process = await starts.start(
      git,
      _argumentsOf(folder, args),
      environment: _settings(null, runsYourPrograms: runsYourPrograms),
    );
    final itself = processNow(process.pid);
    unawaited(process.stdin.close());
    final ended = Completer<ProcessResult>();
    final took = Stopwatch()..start();
    // When something last came of it, or it was looked at.
    var last = Duration.zero;
    // Ended by its limit: its exit is none of its own from then on.
    var late = false;
    late final void Function() looks;
    Timer? look;
    bool isQuiet() => took.elapsed - last >= quietWithin;
    // A push has so long in all, whatever it tells meanwhile.
    bool isOver() => runsYourPrograms && took.elapsed >= pushesWithin;
    Future<void> looked() async {
      if (!isQuiet() && !isOver()) return looks();
      final under = await startedBy(process.pid, starts: starts);
      if (ended.isCompleted) return;
      if (!isQuiet() && !isOver()) return looks();
      final asks = isQuiet() && _asksIn(under);
      if (!asks && !isOver() && (runsYourPrograms || under.any(_worksHere))) {
        last = took.elapsed;
        return looks();
      }
      late = true;
      // Its end waits for no other git: the one that tells its remote's address
      // may not answer either, and a push that took too long names no remote.
      final (host, _) = await (
        asks || !runsYourPrograms
            ? _unreached(folder, remote, asks: asks)
            : Future.value(''),
        endWhole([?itself, ...under], starts: starts),
      ).wait;
      ended.complete(
        _failed(switch ((asks, runsYourPrograms)) {
          (true, _) =>
            'nobody gave the password for $host within '
                '${limitWords(quietWithin)}',
          (_, true) => 'it took more than ${limitWords(pushesWithin)}',
          _ => 'nothing came from $host for ${limitWords(quietWithin)}',
        }),
      );
    }

    looks = () {
      final quiet = quietWithin - (took.elapsed - last);
      final over = pushesWithin - took.elapsed;
      look = Timer(runsYourPrograms && over < quiet ? over : quiet, looked);
    };
    looks();
    unawaited(() async {
      final (out, err) = await (
        text.decoder.bind(process.stdout).map((printed) {
          last = took.elapsed;
          return printed;
        }).join(),
        _heard(text.decoder.bind(process.stderr), (line) {
          last = took.elapsed;
          said?.call(line);
        }),
      ).wait;
      final code = await process.exitCode;
      if (late) return;
      look?.cancel();
      ended.complete(ProcessResult(process.pid, code, out, err));
    }());
    return ended.future;
  }

  /// Starts git with [args] in [folder] as [run] runs it, for a reader that
  /// takes what it prints as it comes, and sets its pace: a batch a review
  /// holds, a diff whose lines wait on a device, an archive on its way into a
  /// folder. It has no limit but its reader, which ends it.
  ///
  /// Throws [ProcessException] when it can't start.
  Future<Process> start(
    String folder,
    List<String> args, {
    bool isGitDir = false,
    bool pathsAsYours = false,
  }) => starts.start(
    git,
    _argumentsOf(folder, args, isGitDir: isGitDir),
    environment: _settings(null, pathsAsYours: pathsAsYours),
  );

  /// What [args], git's, do: its verb, as `diff`.
  static String verbOf(List<String> args) {
    for (var at = 0; at < args.length; at++) {
      if (args[at] == '-c') {
        at++;
      } else if (!args[at].startsWith('-')) {
        return args[at];
      }
    }
    return args.isEmpty ? '' : args.first;
  }

  static List<String> _argumentsOf(
    String? folder,
    List<String> args, {
    bool isGitDir = false,
  }) => [
    if (folder != null) ...isGitDir ? ['--git-dir=$folder'] : ['-C', folder],
    ...args,
  ];

  /// What a run's environment adds to the server's: [environment] and [adding],
  /// then this class's settings, over any there. The one of the paths is given
  /// so too, after those the environment gives itself, as git's `-c` would be.
  Map<String, String> _settings(
    Map<String, String>? adding, {
    bool runsYourPrograms = false,
    bool pathsAsYours = false,
  }) {
    final given = {...?environment, ...?adding};
    const settings = 'GIT_CONFIG_COUNT';
    final there =
        int.tryParse(
          given[settings] ?? Platform.environment[settings] ?? '',
        ) ??
        0;
    return {
      ...given,
      'GIT_TERMINAL_PROMPT': '0',
      if (!runsYourPrograms) 'GIT_OPTIONAL_LOCKS': '0',
      if (!runsYourPrograms && !pathsAsYours) ...{
        settings: '${there + 1}',
        'GIT_CONFIG_KEY_$there': 'core.quotePath',
        'GIT_CONFIG_VALUE_$there': 'false',
      },
    };
  }

  /// A run that failed for a reason of its remote's, [words], as git tells one.
  static ProcessResult _failed(String words) =>
      ProcessResult(0, 128, '', words);

  /// The host of [remote], which a run in [folder] didn't reach, asked no more
  /// from then on if it [asks] for a password.
  Future<String> _unreached(
    String folder,
    String remote, {
    required bool asks,
  }) async {
    final host = UnansweredRemotes.hostOf(await _addressOf(folder, remote));
    if (asks) unanswered.add(host);
    return host;
  }

  /// The address of [remote], a remote of [folder]'s repository or an address
  /// itself, as git asks it.
  Future<String> _addressOf(String folder, String remote) async {
    try {
      final told = await run(folder, ['ls-remote', '--get-url', remote]);
      final address = '${told.stdout}'.trim();
      if (told.exitCode == 0 && address.isNotEmpty) return address;
    } on ProcessException {
      // What it's called says it as well.
    }
    return remote;
  }

  /// What [told], a git's stderr, says but for its progress, with [said] told
  /// each line of it as it comes: git ends one of its progress with a carriage
  /// return, and counts in it.
  static Future<String> _heard(
    Stream<String> told,
    void Function(String line) said,
  ) async {
    final words = <String>[];
    var rest = '';
    void hear(String line) {
      said(line);
      if (!_counts.hasMatch(line)) words.add(line);
    }

    await for (final piece in told) {
      final lines = '$rest$piece'.split(RegExp(r'[\r\n]'));
      rest = lines.removeLast();
      lines.forEach(hear);
    }
    if (rest.isNotEmpty) hear(rest);
    return words.join('\n');
  }

  /// A line of git's progress, as `remote: Counting objects:  50% (1/2)`.
  static final _counts = RegExp(r'^(?:remote: )?[A-Z][a-z ]+: +\d+(?:%|,)');

  /// Whether one of [under], what a git that goes out started, asks for a
  /// password: a program that isn't git's or its connection's, under the part
  /// of git that speaks to a remote over HTTP, as your askpass program or a
  /// credential helper is; or, under ssh, the askpass program it runs, as it
  /// runs a proxy's too. Your `pre-push` hook is under neither.
  bool _asksIn(List<StartedProcess> under) {
    final byPid = {for (final each in under) each.pid: each};
    final askpass =
        environment?['SSH_ASKPASS'] ?? Platform.environment['SSH_ASKPASS'];
    return under.any((each) {
      final name = _nameOf(each);
      if (name == 'git' || name == 'ssh' || _speaksHttp(name)) return false;
      for (var by = byPid[each.by]; by != null; by = byPid[by.by]) {
        final name = _nameOf(by);
        if (_speaksHttp(name)) return true;
        if (name == 'ssh') {
          return each.command.contains('askpass') ||
              askpass != null &&
                  askpass.isNotEmpty &&
                  each.command.contains(askpass);
        }
      }
      return false;
    });
  }

  static bool _speaksHttp(String name) => name.startsWith('git-remote-');

  /// Whether [each], which a fetch started, works on this computer alone, as it
  /// checks that all it fetched is there, or tidies after it.
  static bool _worksHere(StartedProcess each) => _here.hasMatch(each.command);

  static final _here = RegExp(r'^(?:\S*/)?git (?:rev-list|maintenance|gc) ');

  static String _nameOf(StartedProcess each) =>
      each.command.split(' ').first.split('/').last;
}

/// What [GitRuns.run] throws for one its `stop` ended before git did (S229):
/// what it reads is no one's. git didn't fail.
final class GitStopped implements Exception {
  const GitStopped(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The remotes whose password nobody gave as git asked for it (S895), by their
/// hosts, which is what a password is asked for. What the server fetches by
/// itself, again and again, asks none of them more, else a window for a
/// password would come back each minute: until you try again, or something
/// starts anew ([askAgain]), or the server does.
final class UnansweredRemotes {
  UnansweredRemotes();

  /// The server's.
  static final here = UnansweredRemotes();

  final _hosts = <String>{};

  bool get isNotEmpty => _hosts.isNotEmpty;

  /// Whether [host] is one, as [hostOf] gives it.
  bool holds(String host) => _hosts.contains(host);

  /// Adds [host], as [hostOf] gives it.
  void add(String host) => _hosts.add(host);

  /// Has each of them asked once more, as you try again.
  void askAgain() => _hosts.clear();

  /// What [address], a remote's, is asked its password for: its scheme, its
  /// user and its host, as `https://github.com` or `git@github.com`, and never
  /// a password it holds; itself, for one with no host, as a folder.
  static String hostOf(String address) {
    if (_shortSsh.firstMatch(address) case final match?) return match[1]!;
    final uri = Uri.tryParse(address);
    if (uri == null || uri.host.isEmpty) return address;
    final user = uri.userInfo.split(':').first;
    return '${uri.scheme}://${user.isEmpty ? '' : '$user@'}${uri.host}'
        '${uri.hasPort ? ':${uri.port}' : ''}';
  }

  /// An address as `git@github.com:owner/app.git`.
  static final _shortSsh = RegExp(r'^([^/:]+@[^/:]+):(?!//)');
}

/// [result]'s words, a git's: what it said of its failure, else what it
/// printed.
String gitWords(ProcessResult result) {
  final words = '${result.stderr}'.trim();
  return words.isEmpty ? '${result.stdout}'.trim() : words;
}
