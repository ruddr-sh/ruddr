import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';

import '../support/fake_api.dart';
import 'thread_races_test.dart' show openSearch, search, startOver, threadOf;

/// What an item of a made-up transcript of Search is.
enum Kind { yours, mail, words, call }

/// One item of a made-up transcript of Search: [id], of [kind], made
/// [minute] minutes after noon on 6 November, its words or command changed
/// [version] times since.
final class Said {
  Said(this.id, this.kind, this.minute);

  final String id;
  final Kind kind;
  final int minute;
  var version = 0;

  String get _text => '$id, version $version';

  DateTime get _at => DateTime.utc(2026, 11, 6, 12, minute);

  /// As the server sends it.
  wire.ChatItem get sent => wire.ChatItem(
    id: id,
    kind: switch (kind) {
      Kind.yours => wire.ChatItemKind.userText,
      Kind.mail => wire.ChatItemKind.fromAgent,
      Kind.words => wire.ChatItemKind.assistantText,
      Kind.call => wire.ChatItemKind.toolCall,
    },
    text: kind == Kind.call ? null : _text,
    truncated: false,
    toolName: kind == Kind.call ? 'Bash' : null,
    toolSummary: kind == Kind.call ? _text : null,
    running: false,
    queued: false,
    fromTerminal: kind == Kind.mail ? 't12' : null,
    fromName: kind == Kind.mail ? 'reviewer' : null,
    at: _at,
  );

  /// As the thread holds it.
  ThreadItem get held => switch (kind) {
    Kind.yours => YourMessage(id: id, at: _at, text: _text),
    Kind.mail => FromAgent(id: id, at: _at, text: _text, terminal: 't12'),
    Kind.words => AgentMessage(id: id, at: _at, text: _text),
    Kind.call => ToolCall(id: id, at: _at, name: 'Bash', summary: _text),
  };

  @override
  String toString() => '$id:${kind.name}';
}

/// What happens to Search after it opens.
sealed class Step {
  const Step();
}

/// The thread reads the page before those it read.
final class ReadOlder extends Step {
  const ReadOlder();

  @override
  String toString() => 'read older';
}

/// The stream brings a new item of [kind].
final class Append extends Step {
  const Append(this.kind);

  final Kind kind;

  @override
  String toString() => 'append ${kind.name}';
}

/// The stream brings the last item again, its words or command changed.
final class Replace extends Step {
  const Replace();

  @override
  String toString() => 'replace the last';
}

/// The last call ends as Codex's does: the stream takes it away and brings
/// the agent's words.
final class EndCall extends Step {
  const EndCall();

  @override
  String toString() => 'end the last call';
}

/// Items of [missed] kinds come while the connection is down, and the stream
/// starts over: the thread reads the newest page again, which holds as many
/// items as it did, the last.
final class StartOver extends Step {
  const StartOver(this.missed);

  final List<Kind> missed;

  @override
  String toString() =>
      'start over after ${[for (final kind in missed) kind.name]}';
}

/// A made-up history of Search and what happens to it: its [items], how
/// far back the server finds a turn's start, [scan] items, or null for a
/// server before S74, whose pages never say where their turns stand; how
/// many items the newest page holds as the chat opens, [newest]; how many
/// items the page before each item holds and how many after it it repeats,
/// by that item's id, [sizes], made up from [random] where not given; and
/// the [steps].
final class Plan {
  Plan(
    this.name, {
    required List<(String, Kind)> items,
    required this.scan,
    required this.newest,
    required this.steps,
    Map<String, (int, int)> sizes = const {},
    this.random,
  }) : _sizes = {...sizes} {
    for (final (id, kind) in items) {
      _add(id, kind);
    }
  }

  final String name;
  final int? scan;
  final int newest;
  final List<Step> steps;
  final Random? random;
  final Map<String, (int, int)> _sizes;

  /// The transcript as it stands, oldest first.
  final items = <Said>[];

  /// Each id ever made, in the order made.
  final _made = <String>[];

  Said _add(String id, Kind kind) {
    final said = Said(id, kind, _made.length);
    _made.add(id);
    items.add(said);
    return said;
  }

  /// A new item of [kind] after the rest.
  Said add(Kind kind) => _add('n${_made.length}', kind);

  /// Where the page before [cursor] ends: at that item, or, once it went,
  /// at the first made after it that stays.
  int _at(String cursor) {
    final made = _made.indexOf(cursor);
    final at = items.indexWhere((item) => _made.indexOf(item.id) >= made);
    return at < 0 ? items.length : at;
  }

  /// Whether the item at [index] starts a turn, as the app reads one: your
  /// message, or a mail right after the agent's words, or first in the
  /// chat.
  bool startsTurn(int index) => switch (items[index].kind) {
    Kind.yours => true,
    Kind.mail => index == 0 || items[index - 1].kind == Kind.words,
    _ => false,
  };

  /// How the whole transcript is drawn, from the chat's start: each item's
  /// shape by its id.
  Map<String, String> truth() => shapesOf(
    entriesOf([for (final item in items) item.held], fromStart: true),
  );

  /// Where the turns stand as the item at [start] begins, as S74 says it:
  /// when the turn the page begins in started no more than [scan] items
  /// before it, or the chat did; else null.
  wire.ChatPageLead? leadAt(int start) {
    final scan = this.scan;
    if (scan == null) return null;
    var began = 0;
    for (var index = start - 1; index >= 0; index--) {
      if (startsTurn(index)) {
        began = index;
        break;
      }
    }
    if (start > 0 && start - began > scan) return null;
    // As the whole transcript draws what would come next: the agent's
    // words, a bubble in a turn of yours; and after a mail, a line of the
    // turn it starts only where the agent's words came last.
    final before = [for (final item in items.take(start)) item.held];
    final at = DateTime.utc(2026, 11, 6, 23);
    final words = AgentMessage(id: 'probe-words', at: at, text: 'Probe.');
    final mail = FromAgent(
      id: 'probe-mail',
      at: at,
      text: 'Probe.',
      terminal: 't12',
    );
    String next(List<ThreadItem> probe) =>
        shapesOf(entriesOf([...before, ...probe], fromStart: true))[words.id]!;
    final yours = next([words]) == 'agent';
    final turnEnded = yours && next([mail, words]) == 'run';
    return wire.ChatPageLead(yours: yours, turnEnded: turnEnded, yourCalls: []);
  }

  /// The page of the items from [start] to [end].
  wire.ChatPage page(int start, int end) => wire.ChatPage(
    items: [for (final item in items.sublist(start, end)) item.sent],
    before: start == 0 ? null : items[start].id,
    lead: leadAt(start),
  );

  /// The page before [cursor], with the items after it it repeats.
  wire.ChatPage olderPage(String cursor) {
    final (size, repeats) = _sizes.putIfAbsent(
      cursor,
      () => switch (random) {
        final random? => (
          1 + random.nextInt(3),
          random.nextInt(4) < 3 ? 0 : 1 + random.nextInt(2),
        ),
        null => (2, 0),
      },
    );
    final at = _at(cursor);
    if (at == 0) return wire.ChatPage(items: []);
    return page(max(0, at - size), min(items.length, at + repeats));
  }

  /// The newest page, of the last [count] items.
  wire.ChatPage newestPage(int count) =>
      page(max(0, items.length - count), items.length);

  /// Puts every page the server can give on [api]: the newest, of the last
  /// [newest] items, and the one before each item made.
  void serve(FakeApi api) {
    api.pages
      ..clear()
      ..[(search.value, null)] = newestPage(newest);
    for (final cursor in _made) {
      api.pages[(search.value, cursor)] = olderPage(cursor);
    }
  }

  @override
  String toString() =>
      '$name: scan ${scan ?? 'none'}, newest $newest, items $items, '
      'steps $steps';
}

/// Each item's shape, by its id, as [entries] draw it: your message, the
/// agent's words in a bubble, or a line of a run.
Map<String, String> shapesOf(List<ThreadEntry> entries) => {
  for (final entry in entries)
    ...switch (entry) {
      Bubble(:final blocks) => {
        for (final block in blocks)
          block.id: block is YourMessage ? 'yours' : 'agent',
      },
      Run(:final lines) => {for (final line in lines) line.id: 'run'},
      _ => const <String, String>{},
    },
};

/// How [thread] is drawn, each item's shape by its id, as the thread's view
/// draws it.
Map<String, String> drawnOf(Thread thread) => shapesOf(
  entriesOf(
    thread.items,
    fromStart: thread.atStart,
    lead: thread.lead,
    untold: thread.untold,
  ),
);

/// Runs [plan] on a new Search, and answers what broke A64's rule first, or
/// null: an item the thread can know the turn of, past a turn's start it
/// holds, a page that said where its turns stand, or the chat's start,
/// drawn other than the whole transcript draws it, or not at all; or an
/// item drawn that changed after a step that wasn't the thread starting
/// over, but for one the thread came to know the turn of.
Future<String?> broken(Plan plan) async {
  final api = FakeApi();
  plan.serve(api);
  final container = await openSearch(api);
  try {
    // The pages the thread read that said where their turns stand, by their
    // ids, since it last started over, with the chat's turn its model told
    // (A131) when it said.
    final told = <List<String>>[];
    void noteTurn() {
      if (api.pages[(search.value, null)] case final page?
          when page.lead != null) {
        told.add([for (final item in page.items) item.id]);
      }
    }

    noteTurn();
    var reads = 0;
    void noteReads() {
      for (final call in api.calls.skip(reads)) {
        if (call case ['history', 2, final String before, _]) {
          final page = api.pages[(search.value, before)];
          if (page?.lead != null) {
            told.add([for (final item in page!.items) item.id]);
          }
        }
      }
      reads = api.calls.length;
    }

    // The ids of the items the thread holds whose turns it can know.
    Set<String> known(List<String> held) {
      final at = {
        for (final (index, item) in plan.items.indexed)
          if (held.contains(item.id)) index,
      };
      final from = [
        if (at.contains(0)) 0,
        for (final index in at)
          if (plan.startsTurn(index) &&
              (plan.items[index].kind == Kind.yours || at.contains(index - 1)))
            index,
        for (final ids in told)
          ?ids
              .where(held.contains)
              .map((id) => plan.items.indexWhere((item) => item.id == id))
              .where((index) => index >= 0)
              .firstOrNull,
      ].fold<int?>(null, (least, index) => min(least ?? index, index));
      return {
        for (final index in at)
          if (from != null && index >= from) plan.items[index].id,
      };
    }

    Map<String, String>? drawnBefore;
    Set<String>? knownBefore;
    String? check(String after, {required bool fresh}) {
      noteReads();
      final thread = container.read(threadProvider(search));
      final held = [for (final item in thread.items) item.id];
      final drawn = drawnOf(thread);
      final knows = known(held);
      final truth = plan.truth();
      for (final id in knows) {
        if (drawn[id] != truth[id]) {
          return '$plan\nafter $after: $id, whose turn the thread can know, '
              'is drawn ${drawn[id] ?? 'not at all'}, the transcript '
              '${truth[id]}; drawn $drawn';
        }
      }
      if (!fresh && drawnBefore != null) {
        for (final MapEntry(key: id, value: was) in drawnBefore!.entries) {
          if (!held.contains(id)) continue;
          if (!knownBefore!.contains(id) && knows.contains(id)) continue;
          if (drawn[id] != was) {
            return '$plan\nafter $after: $id, drawn $was, is drawn '
                '${drawn[id] ?? 'not at all'}; drawn $drawn';
          }
        }
      }
      drawnBefore = drawn;
      knownBefore = knows;
      return null;
    }

    if (check('the chat opens', fresh: true) case final broke?) return broke;
    for (final (index, step) in plan.steps.indexed) {
      final held = {
        for (final item in container.read(threadProvider(search)).items)
          item.id,
      };
      var fresh = false;
      switch (step) {
        case ReadOlder():
          plan.serve(api);
          await threadOf(container).loadOlder();
        case Append(:final kind):
          await api.tell(
            search.value,
            wire.ChatEvent(
              kind: wire.ChatEventKind.items,
              items: [plan.add(kind).sent],
            ),
          );
        case Replace():
          final last = plan.items.last;
          last.version++;
          await api.tell(
            search.value,
            wire.ChatEvent(kind: wire.ChatEventKind.items, items: [last.sent]),
          );
        case EndCall():
          if (plan.items.last.kind != Kind.call) continue;
          final call = plan.items.removeLast();
          await api.tell(
            search.value,
            wire.ChatEvent(
              kind: wire.ChatEventKind.items,
              removedIds: [call.id],
              items: [plan.add(Kind.words).sent],
            ),
          );
        case StartOver(:final missed):
          missed.forEach(plan.add);
          plan.serve(api);
          final page = api.pages[(search.value, null)]!;
          // One that doesn't reach what the thread holds starts it again.
          fresh = !page.items.any((item) => held.contains(item.id));
          if (fresh) told.clear();
          noteTurn();
          await startOver(api);
      }
      if (check('step ${index + 1}, $step', fresh: fresh) case final broke?) {
        return broke;
      }
    }
    return null;
  } finally {
    container.dispose();
  }
}

/// A made-up history of Search and what happens to it, from [seed].
Plan generated(int seed) {
  final random = Random(seed);
  Kind kind() => switch (random.nextInt(10)) {
    < 3 => Kind.words,
    < 6 => Kind.call,
    < 7 => Kind.yours,
    _ => Kind.mail,
  };
  return Plan(
    'seed $seed',
    items: [
      for (
        var index = 0, count = 4 + random.nextInt(12);
        index < count;
        index++
      )
        ('i$index', kind()),
    ],
    scan: switch (random.nextInt(6)) {
      0 => null,
      final at => const [1, 2, 3, 4, 6][at - 1],
    },
    newest: 1 + random.nextInt(4),
    steps: [
      for (
        var index = 0, count = 3 + random.nextInt(10);
        index < count;
        index++
      )
        switch (random.nextInt(10)) {
          < 4 => const ReadOlder(),
          < 6 => Append(kind()),
          < 7 => const Replace(),
          < 8 => const EndCall(),
          _ => StartOver([
            for (var each = random.nextInt(6); each > 0; each--) kind(),
          ]),
        },
    ],
    random: random,
  );
}

void main() {
  test(
    "Given Search's made-up histories of A64's five repros, their pages overlapping or not, saying where their turns stand or not, as the server scans, "
    'when the thread opens each and takes its steps, reading older pages, taking what the stream appends, takes away and brings again, and starting over, '
    'then what it draws as yours or as a run stays so, but for what comes before a turn it can know, until it comes to know it, and is drawn as the whole transcript draws it.',
    () async {
      final plans = [
        // A64's first round: a page that doesn't say, with the mail that
        // starts the newest page's turn.
        Plan(
          'an older page that does not say',
          items: const [
            ('c0', Kind.call),
            ('c1', Kind.call),
            ('w2', Kind.words),
            ('mail', Kind.mail),
            ('call', Kind.call),
            ('reply', Kind.words),
          ],
          scan: 1,
          newest: 2,
          sizes: const {'call': (1, 0)},
          steps: const [ReadOlder()],
        ),
        // Its second: the call the lead holds from ends as Codex's does.
        Plan(
          'the lead page call ending',
          items: const [
            ('x0', Kind.call),
            ('x1', Kind.call),
            ('grep', Kind.call),
            ('status', Kind.call),
            ('fetch', Kind.call),
            ('planned', Kind.words),
            ('mail', Kind.mail),
            ('active', Kind.call),
          ],
          scan: 1,
          newest: 1,
          sizes: const {
            'active': (2, 0),
            'planned': (1, 0),
            'fetch': (1, 0),
            'status': (1, 0),
          },
          steps: const [
            ReadOlder(),
            ReadOlder(),
            ReadOlder(),
            ReadOlder(),
            EndCall(),
          ],
        ),
        // Its third: a page that doesn't say repeats the newest page.
        Plan(
          'an older page repeating the newest',
          items: const [
            ('c0', Kind.call),
            ('c1', Kind.call),
            ('w2', Kind.words),
            ('mail', Kind.mail),
            ('call', Kind.call),
            ('words', Kind.words),
          ],
          scan: 1,
          newest: 2,
          sizes: const {'call': (1, 2)},
          steps: const [ReadOlder()],
        ),
        // The second round's recount, in a server's own terms: once K2
        // stopped waiting, the newest page read again brings a turn's start
        // after what it drew as yours (seed 2933 at 6000 seeds).
        Plan(
          'a start after what K2 drew as yours',
          items: const [
            ('i0', Kind.words),
            ('i1', Kind.call),
            ('i2', Kind.call),
            ('i3', Kind.mail),
            ('i4', Kind.call),
            ('i5', Kind.words),
          ],
          scan: null,
          newest: 2,
          sizes: const {'i4': (1, 0), 'i3': (1, 0)},
          steps: const [
            ReadOlder(),
            ReadOlder(),
            StartOver([Kind.mail]),
          ],
        ),
        // The newest page read again says where its turns stand, where no
        // page the thread read did (seed 21).
        Plan(
          'a newest page read again that says',
          items: const [
            ('w0', Kind.words),
            ('w1', Kind.words),
            ('w2', Kind.words),
            ('mail', Kind.mail),
            ('call', Kind.call),
            ('words', Kind.words),
          ],
          scan: 2,
          newest: 3,
          steps: const [
            StartOver([Kind.words]),
          ],
        ),
      ];

      final broke = [for (final plan in plans) ?await broken(plan)];

      expect(broke, isEmpty);
    },
  );

  test(
    "Given Search's made-up histories from seeds 0 to 99, their pages overlapping or not, saying where their turns stand or not, as the server scans, "
    'when the thread opens each and takes its steps, reading older pages, taking what the stream appends, takes away and brings again, and starting over, '
    'then what it draws as yours or as a run stays so, but for what comes before a turn it can know, until it comes to know it, and is drawn as the whole transcript draws it.',
    () async {
      final broke = [
        for (var seed = 0; seed <= 99; seed++) ?await broken(generated(seed)),
      ];

      expect(broke, isEmpty);
    },
  );

  test(
    "Given Search's made-up histories from seeds 100 to 199, their pages overlapping or not, saying where their turns stand or not, as the server scans, "
    'when the thread opens each and takes its steps, reading older pages, taking what the stream appends, takes away and brings again, and starting over, '
    'then what it draws as yours or as a run stays so, but for what comes before a turn it can know, until it comes to know it, and is drawn as the whole transcript draws it.',
    () async {
      final broke = [
        for (var seed = 100; seed <= 199; seed++)
          ?await broken(generated(seed)),
      ];

      expect(broke, isEmpty);
    },
  );

  test(
    "Given Search's made-up histories from seeds 200 to 299, their pages overlapping or not, saying where their turns stand or not, as the server scans, "
    'when the thread opens each and takes its steps, reading older pages, taking what the stream appends, takes away and brings again, and starting over, '
    'then what it draws as yours or as a run stays so, but for what comes before a turn it can know, until it comes to know it, and is drawn as the whole transcript draws it.',
    () async {
      final broke = [
        for (var seed = 200; seed <= 299; seed++)
          ?await broken(generated(seed)),
      ];

      expect(broke, isEmpty);
    },
  );

  test(
    "Given Search's made-up histories from seeds 300 to 399, their pages overlapping or not, saying where their turns stand or not, as the server scans, "
    'when the thread opens each and takes its steps, reading older pages, taking what the stream appends, takes away and brings again, and starting over, '
    'then what it draws as yours or as a run stays so, but for what comes before a turn it can know, until it comes to know it, and is drawn as the whole transcript draws it.',
    () async {
      final broke = [
        for (var seed = 300; seed <= 399; seed++)
          ?await broken(generated(seed)),
      ];

      expect(broke, isEmpty);
    },
  );

  test(
    "Given Search's made-up histories from seeds 400 to 499, their pages overlapping or not, saying where their turns stand or not, as the server scans, "
    'when the thread opens each and takes its steps, reading older pages, taking what the stream appends, takes away and brings again, and starting over, '
    'then what it draws as yours or as a run stays so, but for what comes before a turn it can know, until it comes to know it, and is drawn as the whole transcript draws it.',
    () async {
      final broke = [
        for (var seed = 400; seed <= 499; seed++)
          ?await broken(generated(seed)),
      ];

      expect(broke, isEmpty);
    },
  );

  test(
    "Given Search's made-up histories from seeds 500 to 599, their pages overlapping or not, saying where their turns stand or not, as the server scans, "
    'when the thread opens each and takes its steps, reading older pages, taking what the stream appends, takes away and brings again, and starting over, '
    'then what it draws as yours or as a run stays so, but for what comes before a turn it can know, until it comes to know it, and is drawn as the whole transcript draws it.',
    () async {
      final broke = [
        for (var seed = 500; seed <= 599; seed++)
          ?await broken(generated(seed)),
      ];

      expect(broke, isEmpty);
    },
  );
}
