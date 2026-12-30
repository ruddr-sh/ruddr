import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:hc_client/hc_client.dart';

import '../agents/launch_recipe.dart';
import '../agents/no_effort.dart';
import '../agents/unread_names.dart' show OnUnread, UnreadIn;
import '../server_clock.dart';
import 'machine_service.dart';
import 'usage_reading.dart';

/// Claude's status line as its hook sends each line it draws (S268; SPEC
/// §23; `hooks/statusline.sh`), its input as it came: the server reads it,
/// stamps it with its own time, and labels the line's terminal only when
/// what the line shows changed, or a newer answer brought the same, so a
/// line drawn again, as an idle chat's is on every refresh, costs a read and
/// no write.
///
/// - **Its usage windows** (S222), `rate_limits`' five hours, week and each
///   model's week, go to `ruddr.limits` as `{at, five_hour, seven_day,
///   model_scoped}`, `at` the second of the newest answer as the line is
///   drawn, which brought them or found them the same (S823; [_cameAt]): at
///   most once a minute, counted from when hc last took them, and only as
///   they or that answer changed, so a line drawn again with neither labels
///   nothing; a change inside the minute goes once it has passed; a change
///   back to the windows labelled goes too; a line with none changes
///   nothing; and one hc refused goes again at the next line. With no answer
///   known, they are as old as the line that first drew them. As the server
///   starts, those of a chat it hasn't read yet wait for its reads, the
///   newest line's alone, and never the line: it's answered at once, its
///   model and effort taken ([readsBefore]).
/// - **Its model and effort** (S48), `model.id` and `effort.level`, go to
///   `ruddr.model` and `ruddr.effort` at once when either changed, as
///   Claude draws its line at once on `/model` and `/effort`: a model that
///   takes no effort names none ([noEffort], S324), whose empty label hc
///   takes away. When that line came goes with them, to `ruddr.model-at`
///   (S989): hc keeps all three on a terminal it lost, and they stand over
///   the answers from before it. One hc refused goes again at the next line.
/// - **The file its session is in** (S778), its `transcript_path`, goes to
///   what follows its sessions ([named]; SessionStarts.named): Claude says
///   there where it is now, at each line, as its hook at a resume from
///   another folder, or a worktree it enters, doesn't.
///
/// Of a terminal it has had no line from, as after the server's restart,
/// it knows what its labels say: the windows its `ruddr.limits` holds,
/// taken then, and the model and effort its labels name.
final class StatusLines {
  StatusLines({
    required this.labelsOf,
    required this.label,
    this.answeredAt,
    this.readsBefore,
    this.named,
    this.unreadOn,
    DateTime Function()? now,
  }) : _now = now ?? serverNow;

  /// The labels terminal `terminal` has now; null for one hc doesn't know.
  final Map<String, String>? Function(String terminal) labelsOf;

  /// Labels terminal `terminal` with `labels`, an empty value removing one;
  /// throws as hc refuses.
  final Future<void> Function(String terminal, Map<String, String> labels)
  label;

  /// When the agent on terminal `terminal`, whose session's transcript is
  /// `transcript`, last had an answer of its model's (S823;
  /// ChatList.lastAnswerOn): null for one on no chat, as a subscription's
  /// read with no message, or when none is known. Without it, none is.
  final Future<DateTime?> Function(String terminal, String? transcript)?
  answeredAt;

  /// What must be read before [answeredAt] can tell of terminal `terminal`,
  /// as the server starts (ChatList.readsBeforeAnswerOn); null once it can.
  /// Without it, it always can.
  final Future<void>? Function(String terminal)? readsBefore;

  /// Hears the file [path] that the line of terminal `terminal` names as its
  /// `session`'s; none hears without it.
  final Future<void> Function(String terminal, String session, String path)?
  named;

  /// What hears the names the lines of terminal `terminal` hold that no
  /// reader knows (S848), at each line; none hears without it.
  final OnUnread? Function(String terminal)? unreadOn;

  /// The fields of a line that are read, or left out, and why
  /// (code.claude.com/docs/en/statusline, 2.1.358's).
  static const _fields = {
    'session_id': 'read',
    'transcript_path': 'read',
    'model': 'read',
    'effort': 'read',
    'rate_limits': 'read',
    'agent': "its launch's own agent, which Ruddr never sets",
    'context_window': 'its context, read from its transcript',
    'cost': 'its own count of money',
    'cwd': 'its folder, which its chat knows',
    'exceeds_200k_tokens': 'its context, read from its transcript',
    'fast_mode': 'how fast it answers, which nothing shows',
    'hook_event_name': 'what drew the line',
    'output_style': 'how it writes, which nothing shows',
    'pr': 'its pull request, read from GitHub',
    'prompt_cache': 'its cache, read from its transcript',
    'prompt_id': 'the message it answers, read from its transcript',
    'session_name': 'its title, read from its transcript',
    'thinking': 'whether it thinks, which nothing shows',
    'version': "its program's version, read from its transcript",
    'vim': 'how its box takes keys',
    'workspace': 'its folders, which its chat knows',
    'worktree': 'its folder, which its chat knows',
  };

  /// The windows of its `rate_limits` that are read, or left out, and why.
  static const _windows = {
    'five_hour': 'read',
    'seven_day': 'read',
    'model_scoped': 'read',
    'overage': 'what you pay past them',
    'spend_limit': "a gateway's limit of money",
  };

  /// Tells the names [input], a line of terminal [terminal], holds that are in
  /// neither list, and what of the model's a line lacks that names one.
  void _tellUnread(String terminal, Map<String, Object?> input) {
    final tell = unreadOn?.call(terminal);
    if (tell == null) return;
    for (final field in input.keys) {
      if (!_fields.containsKey(field)) tell(UnreadIn.statusLine, field);
    }
    if (input['rate_limits'] case final Map<Object?, Object?> limits) {
      for (final window in limits.keys) {
        if (!_windows.containsKey(window)) tell(UnreadIn.usageWindow, window);
      }
    }
    if (input['model'] case final Map<Object?, Object?> model
        when model['id'] is! String) {
      tell(UnreadIn.statusLineWithout, 'model.id');
    }
  }

  final DateTime Function() _now;

  /// The second it is now.
  int get _second => _now().millisecondsSinceEpoch ~/ 1000;

  /// How long after hc took a line's windows the next change may go.
  static const every = Duration(minutes: 1);

  final _lines = <String, _Line>{};

  /// Takes the line [input] that terminal [terminal]'s status line drew,
  /// as JSON: labels the terminal with what changed, as this class says.
  /// An input that isn't a JSON object changes nothing. [started] is when
  /// the terminal started, as hc tells it, so a terminal that takes the
  /// address of one gone, as after hc's restart, starts with what its own
  /// labels say.
  ///
  /// A terminal's lines are taken one at a time, in the order they came.
  Future<void> take(String terminal, String input, {int? started}) =>
      // As it came, whatever is waited for before it's read.
      _inTurn(terminal, _Drawn(input, started: started, cameAt: _now()));

  /// Takes [drawn] after terminal [terminal]'s lines before it; [again], one
  /// that waited, unless a newer took its place meanwhile, or its terminal
  /// went.
  Future<void> _inTurn(String terminal, _Drawn drawn, {bool again = false}) {
    final taken = (_taking[terminal] ?? Future<void>.value()).then((_) async {
      if (again && !identical(_waiting[terminal], drawn)) return;
      _waiting.remove(terminal);
      await _take(terminal, drawn);
    });
    _taking[terminal] = taken;
    return taken.whenComplete(() {
      if (identical(_taking[terminal], taken)) _taking.remove(terminal);
    });
  }

  /// The line each terminal's being taken, the last that came.
  final _taking = <String, Future<void>>{};

  /// Each terminal's newest line whose windows wait for [readsBefore].
  final _waiting = <String, _Drawn>{};

  /// Takes terminal [terminal]'s line [drawn] again, for its windows, once
  /// [reads] are done: one it can't take then goes again at the next line.
  void _takeAfter(Future<void> reads, String terminal, _Drawn drawn) {
    _waiting[terminal] = drawn;
    reads.then((_) => _inTurn(terminal, drawn, again: true)).ignore();
  }

  /// The terminals it knows a line of: each one hc has that drew one.
  Set<String> get known => {..._lines.keys};

  /// Follows hc's [changes], so what it knows of a terminal goes with the
  /// terminal: once hc removes it, or a snapshot, after a time the server
  /// missed hc's own word, no longer has it. Cancel what it returns to
  /// stop.
  StreamSubscription<HcChange> follow(Stream<HcChange> changes) =>
      changes.listen(
        (change) => switch (change) {
          HcRemoved(:final terminal) => _forget(
            (address) => address == terminal.address,
          ),
          HcResync(:final terminals) => _forget(
            (address) => !terminals.containsKey(address),
          ),
          HcAdded() || HcChanged() => null,
        },
      );

  void _forget(bool Function(String terminal) gone) {
    _lines.removeWhere((terminal, _) => gone(terminal));
    _waiting.removeWhere((terminal, _) => gone(terminal));
  }

  Future<void> _take(String terminal, _Drawn drawn) async {
    final _Drawn(:input, :started, :cameAt) = drawn;
    final came = cameAt.millisecondsSinceEpoch ~/ 1000;
    final Object? json;
    try {
      json = jsonDecode(input);
    } on FormatException {
      return;
    }
    if (json is! Map<String, Object?>) return;
    _tellUnread(terminal, json);
    if (json case {
      'session_id': final String session,
      'transcript_path': final String path,
    }) {
      await named?.call(terminal, session, path);
    }
    var line = _lines[terminal];
    if (line == null || line.started != started) {
      line = _lines[terminal] = _Line.of(
        labelsOf(terminal) ?? const {},
        started: started,
      );
    }
    final labels = <String, String>{};
    String? limits;
    int? dated;
    if (windowsOf(json) case final windows?) {
      if (windows != line.drawn) {
        line
          ..drawn = windows
          ..drewFirst = came;
      }
      final taken = line.taken;
      if (readsBefore?.call(terminal) case final reads?) {
        _takeAfter(reads, terminal, drawn);
      } else if (taken == null || _second - taken >= every.inSeconds) {
        // At each draw anew: the answer that brought them may be written
        // only after their first.
        final answered = await _answeredAt(terminal, json);
        // Its terminal went, or another took its address, meanwhile.
        if (!identical(_lines[terminal], line)) return;
        dated = answered == null
            ? line.drewFirst
            : _cameAt(answered, json, came);
        if (windows != line.labelled || dated != line.dated) {
          labels[MachineService.limitsLabel] =
              '{"at":$dated,${windows.substring(1)}';
          limits = windows;
        }
      }
    }
    final model = switch (json['model']) {
      {'id': final String id} when id.isNotEmpty => id,
      _ => null,
    };
    final effort = switch (json['effort']) {
      {'level': final String level} => level,
      _ => noEffort,
    };
    final choice = '$model $effort';
    if (model != null && choice != line.chosen) {
      labels[LaunchRecipe.modelLabel] = model;
      labels[LaunchRecipe.effortLabel] = effort;
      labels[LaunchRecipe.modelAtLabel] = cameAt.toUtc().toIso8601String();
    }
    if (labels.isEmpty) return;
    try {
      await label(terminal, labels);
    } on Object {
      // It goes again at the next line.
      return;
    }
    if (limits != null) {
      line
        ..labelled = limits
        ..dated = dated
        ..taken = _second;
    }
    if (labels.containsKey(LaunchRecipe.modelLabel)) line.chosen = choice;
  }

  /// When the agent whose line [input] terminal [terminal] drew last had an
  /// answer ([answeredAt]); null for none known.
  Future<DateTime?> _answeredAt(
    String terminal,
    Map<String, Object?> input,
  ) async => answeredAt?.call(terminal, switch (input['transcript_path']) {
    final String path when path.isNotEmpty => path,
    _ => null,
  });

  /// The second the usage windows of the line [input], drawn at second
  /// [drawn], came to its agent, whose last answer was at [answered] (S823).
  /// A line tells no time of theirs, and is drawn again long after them: as
  /// a command ends, as a window does, which Claude then leaves out, or to
  /// a server that started since. So they came with that answer, or as its
  /// five hours began when that's later, as no figure is older than its
  /// window (Claude at rest reads a new one with no answer), and never
  /// after the line.
  static int _cameAt(
    DateTime answered,
    Map<String, Object?> input,
    int drawn,
  ) {
    final came = answered.millisecondsSinceEpoch ~/ 1000;
    final began = switch (input['rate_limits']) {
      {'five_hour': {'resets_at': final num resets}} when resets.isFinite =>
        resets.toInt() - UsageReading.fiveHours * 60,
      _ => came,
    };
    return min(drawn, max(came, began));
  }

  /// The usage windows of a status line's [input], as its label holds them
  /// beside its time, JSON in one form for the same windows: `five_hour`
  /// and `seven_day`, each its `used_percentage` and `resets_at`, and
  /// `model_scoped`, each model's `display_name`, `utilization` and
  /// `resets_at`; each only when the line has it. Null for a line with
  /// none, as before Claude's first answer.
  static String? windowsOf(Map<String, Object?> input) {
    final limits = input['rate_limits'];
    if (limits is! Map) return null;
    Map<String, Object?> window(Map<Object?, Object?> value) => {
      'used_percentage': value['used_percentage'],
      'resets_at': value['resets_at'],
    };
    final models = limits['model_scoped'];
    final windows = {
      if (limits['five_hour'] case final Map<Object?, Object?> five)
        'five_hour': window(five),
      if (limits['seven_day'] case final Map<Object?, Object?> week)
        'seven_day': window(week),
      if (models is List && models.isNotEmpty)
        'model_scoped': [
          for (final model in models)
            if (model is Map)
              {
                'display_name': model['display_name'],
                'utilization': model['utilization'],
                'resets_at': model['resets_at'],
              },
        ],
    };
    return windows.isEmpty ? null : jsonEncode(windows);
  }
}

/// One line a terminal drew: its [input] as it came, when that terminal
/// [started], and when it came ([cameAt]).
final class _Drawn {
  const _Drawn(this.input, {required this.started, required this.cameAt});

  final String input;
  final int? started;
  final DateTime cameAt;
}

/// What the server knows of one terminal's status line.
final class _Line {
  _Line(this.started);

  /// As terminal labels [labels] tell it: the windows its `ruddr.limits`
  /// holds and its time, taken then, so the next change goes a minute
  /// after; the model and effort its labels name.
  factory _Line.of(Map<String, String> labels, {int? started}) {
    final line = _Line(started);
    try {
      if (jsonDecode(labels[MachineService.limitsLabel] ?? '')
          case final Map<String, Object?> kept) {
        final at = kept.remove('at');
        if (at is int) {
          final windows = StatusLines.windowsOf({'rate_limits': kept});
          line
            ..labelled = windows
            ..dated = at
            ..taken = at
            ..drawn = windows
            ..drewFirst = at;
        }
      }
    } on FormatException {
      // None it can read: the line's first windows go at once.
    }
    if (labels[LaunchRecipe.modelLabel] case final model?) {
      line.chosen = '$model ${labels[LaunchRecipe.effortLabel] ?? noEffort}';
    }
    return line;
  }

  /// When its terminal started, as hc tells it.
  final int? started;

  /// The windows hc last took, the second their label dates them, and when
  /// hc took them.
  String? labelled;
  int? dated;
  int? taken;

  /// The windows the line drew last, and the second it first drew them.
  String? drawn;
  int? drewFirst;

  /// The model and effort hc last took, as `<model> <effort>`.
  String? chosen;
}
