import 'dart:math' as math;

import 'package:ruddr_client/word_edits.dart' show diffOf;

import 'chat.dart';
import 'role.dart';

// What you change in a role's or a team template's file, made on the file as
// an agent has written it since you read it (A569; agents.md, *A role*):
// yours and theirs together where they touch different lines, or different
// members of a team, and neither where they touch the same. And where your
// cursor stands in a text an agent changed under it.

/// [yours], which you made of [read], made on [theirs], the same file as it
/// is now, in its reading; null where the two touch the same lines of a
/// role's instructions, what it runs on, or the same member of a team.
///
/// All three are roles, or all team templates.
TemplateFile? mergedFile({
  required TemplateFile read,
  required TemplateFile yours,
  required TemplateFile theirs,
}) => switch ((read, yours, theirs)) {
  (final RoleFile read, final RoleFile yours, final RoleFile theirs) =>
    _mergedRole(read, yours, theirs),
  (
    final TeamTemplate read,
    final TeamTemplate yours,
    final TeamTemplate theirs,
  ) =>
    _mergedTeam(read, yours, theirs),
  _ => throw ArgumentError('a role and a team template never meet'),
};

/// Whether [yours] says what [file] holds, so that there's nothing of it to
/// write: a role's instructions without the blank lines at either end, which
/// its file never keeps.
bool saysTheSame(TemplateFile yours, TemplateFile file) =>
    switch ((yours, file)) {
      (final RoleFile yours, final RoleFile file) =>
        _runsOn(yours.role) == _runsOn(file.role) &&
            yours.body.trim() == file.body.trim(),
      (final TeamTemplate yours, final TeamTemplate file) =>
        yours.about.trim() == file.about.trim() &&
            _alike(yours.coordinator, file.coordinator) &&
            yours.coordinator.name == file.coordinator.name &&
            _sameMembers(yours, file),
      _ => false,
    };

/// [yours] to write over [theirs] whole, as Save mine does: what the app
/// shows of it yours, and what it doesn't, as a role's lane, the file's.
TemplateFile yoursOver(TemplateFile yours, TemplateFile theirs) =>
    switch ((yours, theirs)) {
      (final RoleFile yours, final RoleFile theirs) => theirs.copyWith(
        role: theirs.role.copyWith(
          agent: yours.role.agent,
          model: yours.role.model,
          effort: yours.role.effort,
        ),
        body: yours.body,
      ),
      (final TeamTemplate yours, final TeamTemplate theirs) => theirs.copyWith(
        coordinator: yours.coordinator,
        members: yours.members,
      ),
      _ => yours,
    };

/// What a role runs on: one choice, as another agent takes other models, and
/// another model other efforts.
(AgentKind, String?, String?) _runsOn(Role role) =>
    (role.agent, role.model, role.effort);

RoleFile? _mergedRole(RoleFile read, RoleFile yours, RoleFile theirs) {
  final body = mergedText(
    read: read.body,
    yours: yours.body,
    theirs: theirs.body,
  );
  final runsOn = _merged(
    _runsOn(read.role),
    _runsOn(yours.role),
    _runsOn(theirs.role),
  );
  if (body == null || runsOn == null) return null;
  final (agent, model, effort) = runsOn;
  return theirs.copyWith(
    role: theirs.role.copyWith(agent: agent, model: model, effort: effort),
    body: body,
  );
}

/// The one of [yours] and [theirs] that changed from [read], or either where
/// they say the same; null where each says another.
T? _merged<T extends Object>(T read, T yours, T theirs) => yours == read
    ? theirs
    : theirs == read || theirs == yours
    ? yours
    : null;

/// [yours], a text you made of [read], made on [theirs], by lines, as git
/// merges a file: null where a line you changed, or one beside it, changed
/// there too, to something else. The blank lines you left at its end stay,
/// as you may be about to write on them, and count for nothing.
String? mergedText({
  required String read,
  required String yours,
  required String theirs,
}) {
  final said = yours.trimRight();
  final end = yours.substring(said.length);
  final base = read.trimRight().split('\n');
  final mine = said.split('\n');
  final others = theirs.trimRight().split('\n');
  final inMine = _matches(base, mine);
  final inOthers = _matches(base, others);
  final merged = <String>[];
  var (atBase, atMine, atOthers) = (0, 0, 0);
  for (;;) {
    // The next line all three hold, or their ends.
    var next = atBase;
    while (next < base.length &&
        (inMine[next] == null || inOthers[next] == null)) {
      next++;
    }
    final ends = next == base.length;
    final toMine = ends ? mine.length : inMine[next]!;
    final toOthers = ends ? others.length : inOthers[next]!;
    final before = base.sublist(atBase, next).join('\n');
    final fromMine = mine.sublist(atMine, toMine);
    final fromOthers = others.sublist(atOthers, toOthers);
    final kept = _merged(
      (next - atBase, before),
      (fromMine.length, fromMine.join('\n')),
      (fromOthers.length, fromOthers.join('\n')),
    );
    if (kept == null) return null;
    merged.addAll(
      kept == (fromMine.length, fromMine.join('\n')) ? fromMine : fromOthers,
    );
    if (ends) return merged.join('\n') + end;
    merged.add(base[next]);
    (atBase, atMine, atOthers) = (next + 1, toMine + 1, toOthers + 1);
  }
}

/// A text's lines, and its words, each mark one of its own.
final _lines = RegExp(r'^.*$', multiLine: true);
final _words = RegExp(r'[\p{L}\p{N}_]+|[^\s\p{L}\p{N}_]', unicode: true);

/// Where [offset] in the text [was] stands in [text], what it became: in its
/// line, wherever that stands now; in one that changed, in its word; and in
/// a word that changed, by what the two hold the same at either end.
int offsetIn(String text, {required String was, required int offset}) =>
    _offsetIn(text, was, offset, [_lines, _words]);

int _offsetIn(String text, String was, int offset, List<RegExp> parts) {
  if (parts.isEmpty) return _offsetByEnds(text, was, offset);
  final before = parts.first.allMatches(was).toList();
  final now = parts.first.allMatches(text).toList();
  final at = _matches(
    [for (final part in before) part[0]!],
    [for (final part in now) part[0]!],
  );
  // What changed around it, between what stands before it and after it still.
  var (fromWas, fromText) = (0, 0);
  var (toWas, toText) = (was.length, text.length);
  for (final (index, part) in before.indexed) {
    if (at[index] case final there?) {
      final found = now[there];
      if (part.end < offset) {
        (fromWas, fromText) = (part.end, found.end);
      } else if (part.start <= offset) {
        return found.start + offset - part.start;
      } else {
        (toWas, toText) = (part.start, found.start);
        break;
      }
    }
  }
  return fromText +
      _offsetIn(
        text.substring(fromText, toText),
        was.substring(fromWas, toWas),
        offset - fromWas,
        parts.sublist(1),
      );
}

int _offsetByEnds(String text, String was, int offset) {
  final least = math.min(was.length, text.length);
  var start = 0;
  while (start < least && was.codeUnitAt(start) == text.codeUnitAt(start)) {
    start++;
  }
  var end = 0;
  while (end < least - start &&
      was.codeUnitAt(was.length - 1 - end) ==
          text.codeUnitAt(text.length - 1 - end)) {
    end++;
  }
  return offset <= start
      ? offset
      : offset >= was.length - end
      ? offset + text.length - was.length
      : math.min(offset, text.length - end);
}

/// Where each part of [base], as a line, stands in [text], as their diff
/// matches them ([diffOf]); null for one that doesn't, or for each past the
/// diff's reach.
List<int?> _matches(List<String> base, List<String> text) {
  final at = List<int?>.filled(base.length, null);
  final diff = diffOf(base, text);
  if (diff == null) return at;
  final gone = diff.deleted.toSet();
  final came = diff.inserted.toSet();
  var there = 0;
  for (var line = 0; line < base.length; line++) {
    if (gone.contains(line)) continue;
    while (came.contains(there)) {
      there++;
    }
    at[line] = there++;
  }
  return at;
}

TeamTemplate? _mergedTeam(
  TeamTemplate read,
  TeamTemplate yours,
  TeamTemplate theirs,
) {
  final coordinator = _mergedAgent(
    read.coordinator,
    yours.coordinator,
    theirs.coordinator,
  );
  if (coordinator == null) return null;
  final before = _byName(read);
  final mine = _byName(yours);
  final others = _byName(theirs);
  final merged = <(String, TeamAgent)>[];
  for (final MapEntry(key: name, value: other) in others.entries) {
    final was = before[name];
    final own = mine[name];
    if (own == null) {
      // One you left out goes, unless it changed there; one that came there
      // stays.
      if (was == null) {
        merged.add((name, other));
      } else if (!_alike(was, other)) {
        return null;
      }
      continue;
    }
    final kept = was == null
        ? (_alikeInRole(own, other) ? other : null)
        : _mergedAgent(was, own, other);
    if (kept == null) return null;
    merged.add((name, kept));
  }
  String? after;
  for (final MapEntry(key: name, value: own) in mine.entries) {
    if (!others.containsKey(name)) {
      final was = before[name];
      if (was == null) {
        // One you added, or gave another name, after the one it follows.
        final at = merged.indexWhere((each) => each.$1 == after);
        merged.insert(
          after == null
              ? 0
              : at < 0
              ? merged.length
              : at + 1,
          (name, own),
        );
      } else if (!_alike(was, own)) {
        // One that went there, which you changed.
        return null;
      }
    }
    after = name;
  }
  return theirs.copyWith(
    coordinator: coordinator,
    members: [for (final (_, member) in merged) member],
  );
}

/// [theirs], or [yours] where only you changed it from [read]; null where
/// both did, each to something else.
TeamAgent? _mergedAgent(TeamAgent read, TeamAgent yours, TeamAgent theirs) {
  bool same(TeamAgent a, TeamAgent b) => a.name == b.name && _alike(a, b);
  if (same(yours, read) || same(yours, theirs)) return theirs;
  return same(theirs, read) ? yours : null;
}

/// Whether [a] and [b] have the same role and run on the same, whatever
/// their names.
bool _alike(TeamAgent a, TeamAgent b) =>
    _alikeInRole(a, b) && a.agent == b.agent;

/// [_alike], but for one that names no agent and runs on its role's, as the
/// other may say.
bool _alikeInRole(TeamAgent a, TeamAgent b) =>
    a.role == b.role &&
    a.model == b.model &&
    a.effort == b.effort &&
    (a.agent == b.agent || a.agent == null || b.agent == null);

bool _sameMembers(TeamTemplate a, TeamTemplate b) {
  final (inA, inB) = (_byName(a), _byName(b));
  if (inA.length != inB.length) return false;
  final names = inB.keys.toList();
  for (final (at, MapEntry(key: name, value: member)) in inA.entries.indexed) {
    if (names[at] != name || !_alike(member, inB[name]!)) return false;
  }
  return true;
}

/// [team]'s members by the names they start with, in their order.
Map<String, TeamAgent> _byName(TeamTemplate team) {
  final names = memberNamesOf(team);
  return {for (final (at, member) in team.members.indexed) names[at]: member};
}
