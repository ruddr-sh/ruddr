// A recording's shape, and how a live run's differs from its kit's (S183;
// test/contract/kits/README.md, The live tier): each line's kind and the
// fields it holds, with what kind of value each holds, never the values
// themselves, so model words, ids and times differ freely. A command line
// is a value that compares whole, once the run's own folders and session
// are normalized.
//
// - A line's kind is what its `type`, `subtype`, `method`, `hook` and
//   `hookEnded` say, outside a list: `type=system subtype=turn_duration`;
//   within a list's item, what they say is that field's shape.
// - A field is its path: `message.content[type=text].text`, a list's
//   items by their own `type`, a string that holds JSON followed into
//   (`stdin>tool_input.command`), a key that's an id as `<id>`, and as
//   maps, whose names are values, hc's labels and a tool's arguments,
//   which the model chose: `labels{}`, `input{}`.
// - A run's recording differs from its kit's where it holds a line of a
//   kind the kit's doesn't, or lacks one it holds; and, within a kind,
//   where it holds a field the kit's lines of that kind don't, lacks one
//   they hold, or holds another kind of value there.
// - Which kinds of item a list holds is what the model said, as a turn
//   that thought or didn't: an item of a kind on one side only is noted,
//   never a difference; the fields of the kinds on both are compared.
// - Each recording compares with its kit's own, kind by kind, field by
//   field: phase for phase, session for session, never with a union
//   across sessions. Only a session's phases (`groupOf`) are a group: a
//   line written as one phase ended or the next began, as Claude's title,
//   may be in either, so a line of a kind its kit's same phase holds none
//   of has the shape of one of its kit's lines of that kind in a phase
//   beside it, and a kit's line of a kind the run's same phase holds none
//   of has a run's line of its shape beside it. Any other recording, an
//   Allow?'s or a question's session, is a group of its own.
import 'dart:convert';

/// A session's phase's recording: its events or its transcript's lines
/// in its launch, its first turn, its image, each of its pick's commands
/// or its resume.
final _phase = RegExp(
  r'^(events|transcripts)/(launch|turn|image|pick-(\d+)|resume)\.jsonl$',
);

/// Where [path] is among its session's phases, in the order the run goes
/// through them; null for a recording that's no session's phase.
int? phaseOf(String path) => switch (_phase.firstMatch(path)) {
  null => null,
  final match => switch (match.group(2)!) {
    'launch' => 0,
    'turn' => 1,
    'image' => 2,
    'resume' => 1 << 20,
    _ => 2 + int.parse(match.group(3)!),
  },
};

/// The group a recording compares in: a session's phases' events, or its
/// phases' transcripts, as one; any other recording, an Allow?'s or a
/// question's session's, alone.
String groupOf(String path) => phaseOf(path) == null
    ? path
    : '${path.substring(0, path.indexOf('/'))}/<phase>.jsonl';

/// The keys whose value says what kind of line, or of item, holds them.
const kindKeys = {'type', 'subtype', 'method', 'hook', 'hookEnded', 'grok'};

/// The keys whose object maps names to values, every name a value.
const mapKeys = {'labels', 'input', 'tool_input', 'arguments'};

/// The fields a command line's recording names its run's own by: its
/// folder, its hooks' folder and the session it resumed.
const ownFields = ['cwd', 'hooks', 'session'];

/// One line's shape: its kind, and each field's path with the kinds of
/// value it holds there.
typedef LineShape = ({String kind, Map<String, Set<String>> fields});

/// The shape of [value], one line of a recording.
LineShape lineShape(Object? value) {
  final kind = <String>[];
  final fields = <String, Set<String>>{};
  void add(String path, String type) => (fields[path] ??= <String>{}).add(type);

  void walk(Object? value, String path, {required bool item}) {
    switch (value) {
      case final Map map:
        if (path.isNotEmpty) add(path, 'an object');
        final named = mapKeys.contains(
          RegExp(r'(\w+)>?$').firstMatch(path)?.group(1),
        );
        for (final MapEntry(:key, :value) in map.entries) {
          final name = '$key';
          if (!named && kindKeys.contains(name) && value is String) {
            // A line's own kind, or within a list's item, a field whose
            // value is its shape.
            if (item) {
              add(_join(path, name), jsonEncode(value));
            } else {
              kind.add('${_join(path, name)}=$value');
            }
            continue;
          }
          walk(
            value,
            named ? '$path{}' : _join(path, _idOrName(name)),
            item: item,
          );
        }
      case final List list:
        add(path, 'a list');
        for (final element in list) {
          final of = switch (element) {
            {'type': final String type} => '$path[type=$type]',
            _ => '$path[]',
          };
          walk(element, of, item: true);
        }
      case final String text:
        add(path, 'a string');
        if (_json(text) case final Object json) {
          walk(json, '$path>', item: item);
        }
      case num _:
        add(path, 'a number');
      case bool _:
        add(path, 'a bool');
      case null:
        add(path, 'a null');
    }
  }

  walk(value, '', item: false);
  int depth(String part) => '.>['
      .split('')
      .fold(
        0,
        (count, mark) => count + part.split('=').first.split(mark).length - 1,
      );
  kind.sort(
    (a, b) => switch (depth(a).compareTo(depth(b))) {
      0 => a.compareTo(b),
      final order => order,
    },
  );
  return (kind: kind.join(' '), fields: fields);
}

/// The differences of [run], a live run's recordings, from [kit], its
/// kit's, of one group (groupOf): each naming its recording, its line and its
/// field, none when only their values differ; and what it [noted]: the
/// items of a kind on one side only. Each recording compares with its
/// kit's own; a line of a session's phase may be in a phase beside it,
/// with the shape of a line there.
({List<String> differs, List<String> noted}) differences(
  Map<String, List<int>> kit,
  Map<String, List<int>> run,
) {
  final out = <String>{};
  final noted = <String>{};
  final kitLines = {
    for (final MapEntry(:key, :value) in kit.entries) key: _lines(key, value),
  };
  final runLines = {
    for (final MapEntry(:key, :value) in run.entries) key: _lines(key, value),
  };
  final kitKinds = {
    for (final MapEntry(:key, :value) in kitLines.entries) key: _kinds(value),
  };
  final runKinds = {
    for (final MapEntry(:key, :value) in runLines.entries) key: _kinds(value),
  };
  final phases = [
    for (final name in {...kit.keys, ...run.keys})
      if (phaseOf(name) != null) name,
  ]..sort((a, b) => phaseOf(a)!.compareTo(phaseOf(b)!));

  /// The phases beside [name], the one before it and the one after.
  List<String> beside(String name) {
    final at = phases.indexOf(name);
    return [
      if (at > 0) phases[at - 1],
      if (at >= 0 && at + 1 < phases.length) phases[at + 1],
    ];
  }

  /// The lines of [kind] in [names]' recordings of [lines], each with its
  /// fields.
  List<_Line> linesOf(
    Map<String, List<({String where, Object? json})>> lines,
    Iterable<String> names,
    String kind,
  ) => [
    for (final name in names)
      for (final (:where, :json)
          in lines[name] ?? const <({String where, Object? json})>[])
        if (lineShape(json) case (
          kind: final of,
          :final fields,
        ) when of == kind)
          (where: where, fields: fields),
  ];

  /// The item of a kind [other] holds none of, that [path] is in.
  String? itemOnlyHere(String path, Map<String, Object?> other) {
    for (final match in RegExp(r'\[type=[^\]]*\]').allMatches(path)) {
      final item = path.substring(0, match.end);
      if (!other.containsKey(item)) return item;
    }
    return null;
  }

  /// What [ran], the run's lines of [kind], hold that [had], its kit's,
  /// don't.
  void extra(String kind, _Kind ran, _Kind had) {
    for (final MapEntry(key: path, value: types) in ran.fields.entries) {
      final kitTypes = had.fields[path];
      if (itemOnlyHere(path, had.fields) case final item?) {
        noted.add(
          '${ran.fields[item]!.values.first}: $item: an item of a kind its '
          'kit\'s ${_kindName(kind)} lines hold none of',
        );
        continue;
      }
      if (kitTypes == null) {
        out.add(
          '${types.values.first}: $path: a field its kit\'s '
          '${_kindName(kind)} lines don\'t hold',
        );
        continue;
      }
      for (final MapEntry(key: type, value: where) in types.entries) {
        if (!kitTypes.containsKey(type)) {
          out.add(
            '$where: $path: $type, where its kit\'s is '
            '${kitTypes.keys.join(' or ')}',
          );
        }
      }
    }
  }

  /// What [had], its kit's lines of [kind], hold that [ran], the run's
  /// lines of it in [name], don't.
  void lacking(String name, String kind, _Kind ran, _Kind had) {
    for (final MapEntry(key: path, value: types) in had.fields.entries) {
      final runTypes = ran.fields[path];
      if (itemOnlyHere(path, ran.fields) case final item?) {
        noted.add(
          '$name: no ${_kindName(kind)} line holds an item $item, as its '
          'kit\'s ${had.fields[item]!.values.first} does',
        );
        continue;
      }
      if (runTypes == null) {
        out.add(
          '$name: no ${_kindName(kind)} line holds $path, as its kit\'s '
          '${types.values.first} does',
        );
        continue;
      }
      for (final MapEntry(key: type, value: where) in types.entries) {
        if (!runTypes.containsKey(type)) {
          out.add(
            '$name: no ${_kindName(kind)} line holds $path as $type, as its '
            'kit\'s $where does',
          );
        }
      }
    }
  }

  /// How [ran], a run's line of [kind], differs from [had], a kit's: each
  /// difference, and the items of a kind on one side only, which are
  /// noted.
  ({List<String> differs, List<String> noted}) unlike(
    String kind,
    _Line ran,
    _Line had,
  ) {
    final differs = <String>[];
    final notes = <String>[];
    final name = _kindName(kind);
    for (final MapEntry(key: path, value: types) in ran.fields.entries) {
      if (itemOnlyHere(path, had.fields) case final item?) {
        notes.add(
          '${ran.where}: $item: an item of a kind its kit\'s $name line '
          '${had.where} holds none of',
        );
        continue;
      }
      final kitTypes = had.fields[path];
      if (kitTypes == null) {
        differs.add(
          '${ran.where}: $path: a field its kit\'s $name line ${had.where} '
          'doesn\'t hold',
        );
        continue;
      }
      for (final type in types.difference(kitTypes)) {
        differs.add(
          '${ran.where}: $path: $type, where its kit\'s ${had.where} is '
          '${kitTypes.join(' or ')}',
        );
      }
    }
    for (final MapEntry(key: path, value: types) in had.fields.entries) {
      if (itemOnlyHere(path, ran.fields) case final item?) {
        notes.add(
          '${ran.where}: no item $item, as its kit\'s $name line '
          '${had.where} holds',
        );
        continue;
      }
      final runTypes = ran.fields[path];
      if (runTypes == null) {
        differs.add(
          '${ran.where}: no $path, as its kit\'s $name line ${had.where} '
          'holds',
        );
        continue;
      }
      for (final type in types.difference(runTypes)) {
        differs.add(
          '${ran.where}: no $path as $type, as its kit\'s ${had.where} holds',
        );
      }
    }
    return (differs: differs, noted: notes);
  }

  /// The comparison of a run's line of [runs] with a kit's of [kits],
  /// of [kind], that differ least; null when either holds none.
  ({List<String> differs, List<String> noted})? closest(
    String kind,
    List<_Line> runs,
    List<_Line> kits,
  ) {
    ({List<String> differs, List<String> noted})? best;
    for (final ran in runs) {
      for (final had in kits) {
        final compared = unlike(kind, ran, had);
        if (best == null || compared.differs.length < best.differs.length) {
          best = compared;
        }
      }
    }
    return best;
  }

  for (final name in {...run.keys, ...kit.keys}) {
    if (name.endsWith('.json') &&
        kit.containsKey(name) &&
        run.containsKey(name)) {
      out.addAll(
        _commandLine(
          name,
          kitLines[name]!.single.json,
          runLines[name]!.single.json,
        ),
      );
    }
    final ranHere = runKinds[name] ?? const <String, _Kind>{};
    final hadHere = kitKinds[name] ?? const <String, _Kind>{};
    for (final MapEntry(key: kind, value: ran) in ranHere.entries) {
      if (hadHere[kind] case final had?) {
        extra(kind, ran, had);
        lacking(name, kind, ran, had);
        continue;
      }
      // A kind its kit's same phase holds none of: each of its lines has
      // the shape of one of its kit's beside it.
      final besideKit = linesOf(kitLines, beside(name), kind);
      if (besideKit.isEmpty) {
        out.add(
          '${ran.first}: ${_kindName(kind)}: a kind of line its kit holds '
          'none of${phases.contains(name) ? ' here or beside it' : ''}',
        );
        continue;
      }
      for (final line in linesOf(runLines, [name], kind)) {
        final compared = closest(kind, [line], besideKit)!;
        out.addAll(compared.differs);
        noted.addAll(compared.noted);
      }
    }
    for (final MapEntry(key: kind, value: had) in hadHere.entries) {
      if (ranHere.containsKey(kind)) continue;
      // A kind the run's same phase holds none of: each of its kit's
      // lines has one of its shape beside it.
      final besideRun = linesOf(runLines, beside(name), kind);
      if (besideRun.isEmpty) {
        out.add(
          '$name: no line of the kind its kit\'s ${had.first} is, '
          '${_kindName(kind)}',
        );
        continue;
      }
      for (final line in linesOf(kitLines, [name], kind)) {
        final compared = closest(kind, besideRun, [line])!;
        out.addAll(compared.differs);
        noted.addAll(compared.noted);
      }
    }
  }
  return (differs: out.toList(), noted: noted.toList());
}

/// A line of a recording: where it is, and each field's path with the
/// kinds of value it holds there.
typedef _Line = ({String where, Map<String, Set<String>> fields});

/// The fields of a kind's lines, each type a field holds with where it
/// first holds it, `<recording>:<line>`, and where the kind's first line
/// is.
typedef _Kind = ({String first, Map<String, Map<String, String>> fields});

Map<String, _Kind> _kinds(List<({String where, Object? json})> lines) {
  final kinds = <String, _Kind>{};
  for (final (:where, :json) in lines) {
    final shape = lineShape(json);
    final kind = kinds[shape.kind] ??= (first: where, fields: {});
    for (final MapEntry(key: path, value: types) in shape.fields.entries) {
      final known = kind.fields[path] ??= {};
      for (final type in types) {
        known.putIfAbsent(type, () => where);
      }
    }
  }
  return kinds;
}

/// A command line's difference: [run]'s `argv` against [kit]'s, whole,
/// once each names its own folders and session by their field's name.
List<String> _commandLine(String name, Object? kit, Object? run) {
  List<String>? normalized(Object? recorded) {
    if (recorded case {'argv': final List argv}) {
      return [
        for (final arg in argv)
          ownFields.fold('$arg', (arg, field) {
            final own = recorded[field];
            return own is String && own.isNotEmpty
                ? arg.replaceAll(own, '<$field>')
                : arg;
          }),
      ];
    }
    return null;
  }

  final (had, ran) = (normalized(kit), normalized(run));
  if (had == null || ran == null) return const [];
  for (var at = 0; at < had.length || at < ran.length; at++) {
    final (was, now) = (
      at < had.length ? jsonEncode(had[at]) : 'nothing',
      at < ran.length ? jsonEncode(ran[at]) : 'nothing',
    );
    if (was != now) {
      return ['$name:1: argv[$at]: $now, where its kit\'s is $was'];
    }
  }
  return const [];
}

/// [bytes], the recording [name], as its lines' JSON, each with where it
/// is, `<name>:<line>`: one for a `.json`. A run of output lines that hold
/// one JSON object together from the line that opens it, `{`, as Grok
/// prints its answers over their lines (S318), is one line where its
/// first is, its answer's fields compared as its readers read them.
List<({String where, Object? json})> _lines(String name, List<int> bytes) {
  final text = utf8.decode(bytes);
  if (name.endsWith('.json')) {
    return [(where: '$name:1', json: jsonDecode(text))];
  }
  final lines = const LineSplitter().convert(text);
  final read = <({String where, Object? json})>[];
  final run = <({String where, Object? json})>[];
  for (var at = 0; at < lines.length; at++) {
    if (lines[at].isEmpty) continue;
    final line = (where: '$name:${at + 1}', json: jsonDecode(lines[at]));
    // Any line once one opened, a value alone in it too.
    if (line.json case {'out': final String said}
        when (line.json as Map).length == 1 &&
            (run.isNotEmpty || (said.startsWith('{') && _json(said) == null))) {
      run.add(line);
      final joined = [
        for (final each in run) (each.json! as Map)['out'] as String,
      ].join('\n');
      if (_json(joined) is Map) {
        read.add((where: run.first.where, json: {'out': joined}));
        run.clear();
      }
      continue;
    }
    read
      ..addAll(run)
      ..add(line);
    run.clear();
  }
  return read..addAll(run);
}

String _kindName(String kind) => kind.isEmpty ? 'kindless' : kind;

String _join(String path, String name) {
  final key = name.contains('.') ? "['$name']" : name;
  if (path.isEmpty) return key;
  return key.startsWith('[') || path.endsWith('>') ? '$path$key' : '$path.$key';
}

/// [name], or `<id>` for a name that's an id: eight characters or more,
/// a digit among them.
String _idOrName(String name) =>
    name.length >= 8 && name.contains(RegExp(r'\d')) ? '<id>' : name;

/// What [text] holds as JSON, when it's an object or a list; else null.
Object? _json(String text) {
  final start = text.trimLeft();
  if (!start.startsWith('{') && !start.startsWith('[')) return null;
  try {
    return switch (jsonDecode(text)) {
      final Map map => map,
      final List list => list,
      _ => null,
    };
  } on FormatException {
    return null;
  }
}
