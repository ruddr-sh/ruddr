import 'dart:async';
import 'dart:convert';

import 'package:hc_client/hc_client.dart';

import '../agents/launch_recipe.dart';
import '../agents/no_effort.dart';
import '../server_clock.dart';
import 'machine_service.dart';

/// Claude's status line as its hook sends each line it draws (S268; SPEC
/// §23; `hooks/statusline.sh`), its input as it came: the server reads it,
/// stamps it with its own time, and labels the line's terminal only when
/// what the line shows changed, so a line drawn again, as an idle chat's
/// is on every refresh, costs a read and no write.
///
/// - **Its usage windows** (S222), `rate_limits`' five hours, week and each
///   model's week, go to `ruddr.limits` as `{at, five_hour, seven_day,
///   model_scoped}`, `at` the second the line first drew them: at most
///   once a minute, counted from when hc last took them, and only as they
///   change, so a line drawn again with the same windows labels nothing,
///   and its label keeps when they last changed; a change inside the minute
///   goes once it has passed, with its own time; a change back to the
///   windows labelled goes too; a line with none changes nothing; and one
///   hc refused goes again at the next line.
/// - **Its model and effort** (S48), `model.id` and `effort.level`, go to
///   `ruddr.model` and `ruddr.effort` at once when either changed, as
///   Claude draws its line at once on `/model` and `/effort`: a model that
///   takes no effort names none ([noEffort], S324), whose empty label hc
///   takes away. One hc refused goes again at the next line.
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
    this.named,
    DateTime Function()? now,
  }) : _now = now ?? serverNow;

  /// The labels terminal `terminal` has now; null for one hc doesn't know.
  final Map<String, String>? Function(String terminal) labelsOf;

  /// Labels terminal `terminal` with `labels`, an empty value removing one;
  /// throws as hc refuses.
  final Future<void> Function(String terminal, Map<String, String> labels)
  label;

  /// Hears the file [path] that the line of terminal `terminal` names as its
  /// `session`'s; none hears without it.
  final Future<void> Function(String terminal, String session, String path)?
  named;

  final DateTime Function() _now;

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
  Future<void> take(String terminal, String input, {int? started}) {
    final taken = (_taking[terminal] ?? Future<void>.value()).then(
      (_) => _take(terminal, input, started),
    );
    _taking[terminal] = taken;
    return taken.whenComplete(() {
      if (identical(_taking[terminal], taken)) _taking.remove(terminal);
    });
  }

  /// The line each terminal's being taken, the last that came.
  final _taking = <String, Future<void>>{};

  /// The terminals it knows a line of: each one hc has that drew one.
  Set<String> get known => {..._lines.keys};

  /// Follows hc's [changes], so what it knows of a terminal goes with the
  /// terminal: once hc removes it, or a snapshot, after a time the server
  /// missed hc's own word, no longer has it. Cancel what it returns to
  /// stop.
  StreamSubscription<HcChange> follow(Stream<HcChange> changes) =>
      changes.listen(
        (change) => switch (change) {
          HcRemoved(:final terminal) => _lines.remove(terminal.address),
          HcResync(:final terminals) => _lines.removeWhere(
            (terminal, _) => !terminals.containsKey(terminal),
          ),
          HcAdded() || HcChanged() => null,
        },
      );

  Future<void> _take(String terminal, String input, int? started) async {
    final Object? json;
    try {
      json = jsonDecode(input);
    } on FormatException {
      return;
    }
    if (json is! Map<String, Object?>) return;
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
    final now = _now().millisecondsSinceEpoch ~/ 1000;
    final labels = <String, String>{};
    String? limits;
    if (windowsOf(json) case final windows?) {
      if (windows != line.drawn) {
        line
          ..seen = now
          ..drawn = windows;
      }
      if ((windows != line.labelled || line.seen != line.dated) &&
          (line.labelled == null ||
              now - (line.taken ?? 0) >= every.inSeconds)) {
        labels[MachineService.limitsLabel] =
            '{"at":${line.seen},${windows.substring(1)}';
        limits = windows;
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
    }
    if (labels.isEmpty) return;
    final seen = line.seen;
    try {
      await label(terminal, labels);
    } on Object {
      // It goes again at the next line.
      return;
    }
    if (limits != null) {
      line
        ..labelled = limits
        ..dated = seen
        ..taken = now;
    }
    if (labels.containsKey(LaunchRecipe.modelLabel)) line.chosen = choice;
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
            ..seen = at;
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
  int? seen;

  /// The model and effort hc last took, as `<model> <effort>`.
  String? chosen;
}
