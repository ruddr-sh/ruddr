import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_mirror.dart';
import 'package:ruddr_server/src/grok/grok_sessions.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirror.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirrors.dart';
import 'package:test/test.dart';

import '../../contract/support/kit.dart';
import '../../support/executables.dart' show writeExecutable;
import '../../support/scratch_files.dart' show takeAway;
import '../../transcripts/support/mirror_lists.dart';
import 'grok_kit.dart';

/// The transcripts a test's server writes itself for its Grok chats
/// (TranscriptMirrors), as `run` has them, following [gateway]: its Grok
/// home a scratch folder, whose runtime's Node is your Grok's
/// ([grokNode]), and which a test writes as Grok keeps its sessions, its
/// store as Grok's kit recorded it ([storesAsAt]) and its files as a
/// recorded rest found them ([keepsAsAt]). Stopped after the test or group
/// that started it (mechanics only).
final class GrokMirrors {
  GrokMirrors._(this.mirrors, this.home);

  /// Follows [gateway], whose first snapshot is in, as the server does once
  /// it starts; each rest read told [onRead]. Its reader runs on your Grok's
  /// Node with your SDK unless [node] is given, as for a test's own SDK
  /// ([grokNodeAlone]), and its rests come at the time it is, or at [now]'s.
  /// What the server would log of them, as a follow that
  /// failed, is printed should the test fail (S397), and told [onLog].
  static Future<GrokMirrors> follow(
    HcGateway gateway, {
    void Function(String session, MirrorRest rest)? onRead,
    String? node,
    DateTime Function()? now,
    void Function(String message)? onLog,
  }) async {
    final scratch = await Directory.systemTemp.createTemp('grok-mirrors.');
    addTearDown(() => takeAway(scratch));
    final home = '${scratch.path}/grok-home';
    await Link(
      '$home/runtime/test/node/bin/node',
    ).create(node ?? grokNode(), recursive: true);
    final mirrors = TranscriptMirrors(
      gateway: gateway,
      folder: '${scratch.path}/transcripts',
      homes: {AgentKind.grok: home},
      onRead: onRead,
      now: now,
      log: (message) {
        printOnFailure(message);
        onLog?.call(message);
      },
    )..start();
    addTearDown(mirrors.close);
    return GrokMirrors._(mirrors, home);
  }

  final TranscriptMirrors mirrors;

  /// The server's mirrors stopped, as the server stops, then following
  /// [gateway], the restarted server's, on the same folders, as it starts
  /// again: before [gateway] starts, so its first snapshot counts; each
  /// rest read told [onRead].
  Future<GrokMirrors> restarted(
    HcGateway gateway, {
    void Function(String session, MirrorRest rest)? onRead,
  }) async {
    await mirrors.close();
    final again = TranscriptMirrors(
      gateway: gateway,
      folder: mirrors.folder,
      homes: mirrors.homes,
      onRead: onRead,
      log: printOnFailure,
    )..start();
    addTearDown(again.close);
    return GrokMirrors._(again, home);
  }

  /// Grok's own folder, `~/.grok`, as the server found it.
  final String home;

  /// Holds the first read the server asks of the next reader it starts
  /// until the returned call, as a reader slow to take what it's asked
  /// holds it (mechanics only): the reader reads as it starts and as the
  /// store changes, but that ask, and those after it, reach it once let
  /// go. Its Node, its runtime's, starts through a script that holds its
  /// input's first line; let go after the test too.
  Future<Future<void> Function()> holdsReaderAsks() async {
    final node = '$home/runtime/test/node/bin/node';
    await Link(node).rename('$node.real');
    final gate = '$node.gate';
    final made = await Process.run('mkfifo', [gate]);
    if (made.exitCode != 0) throw StateError('mkfifo: ${made.stderr}');
    await File(node).writeAsString(r'''#!/bin/bash
# The reader's Node, its input's first line held until its gate opens.
exec "$0.real" "$@" < <(
  exec 3<> "$0.gate"
  IFS= read -r ask || exit 0
  IFS= read -r _ <&3
  printf '%s\n' "$ask"
  exec cat
)
''');
    final executable = await Process.run('chmod', ['+x', node]);
    if (executable.exitCode != 0) {
      throw StateError('chmod: ${executable.stderr}');
    }
    var open = false;
    Future<void> letGo() async {
      if (open) return;
      open = true;
      // Read and write, so it never waits for the script to take it, and
      // open till the test's end, so a script that comes later finds it.
      final opening = await File(gate).open(mode: FileMode.write);
      addTearDown(opening.close);
      await opening.writeString('go\n');
    }

    addTearDown(letGo);
    return letGo;
  }

  /// Has session [id] hold the store Grok's kit recorded of session
  /// [recorded] at [phase], its `session.sqlite` and its `meta.json`: its
  /// own, unless another's is named, as a chat's whose session the server
  /// picked.
  Future<void> storesAsAt(String id, String phase, {String? recorded}) async {
    for (final name in const ['session.sqlite', 'meta.json']) {
      final file = File('${grokSessionFolder(home, id)}/$name');
      await file.create(recursive: true);
      await file.writeAsBytes(
        Kit.named('grok').bytes('history/$phase/${recorded ?? id}/$name'),
      );
    }
  }

  /// Has the next reader the server starts be one the returned call stops, by a
  /// signal, so it reads and gives nothing more, until the test's end (S880;
  /// mechanics only). Its Node, its runtime's, starts through a script that
  /// tells its pid.
  Future<void Function()> stopsReader() async {
    final node = '$home/runtime/test/node/bin/node';
    await Link(node).rename('$node.real');
    writeExecutable(node, r'''#!/bin/bash
# The reader's Node, its pid told first.
echo $$ > "$0.pid"
exec "$0.real" "$@"
''');
    int? stopped;
    // Before the server's stop, which ends it.
    addTearDown(() {
      if (stopped case final pid?) Process.killPid(pid, ProcessSignal.sigcont);
    });
    return () {
      stopped = int.parse(File('$node.pid').readAsStringSync().trim());
      Process.killPid(stopped!, ProcessSignal.sigstop);
    };
  }

  /// Has session [id] hold a store with no turn yet, as Grok makes one before
  /// your first message (S880): its kit's, moved there whole.
  Future<void> storesEmpty(String id) async {
    final sessions = await sessionsAt('turn', grokRecordedSession);
    RunningGrok(sessions, grokRecordedSession)
      ..goesBackTo(0)
      ..end();
    final folder = Directory(grokSessionFolder(home, id));
    await folder.parent.create(recursive: true);
    await Directory('$sessions/$grokRecordedSession').rename(folder.path);
  }

  /// Has session [id]'s store, as [storesAsAt] wrote it, hold its goal
  /// with [status] after [idleRounds] goal turns with no call
  /// ([grokGoalHolds]).
  void goalHolds(String id, {required String status, int idleRounds = 0}) =>
      grokGoalHolds(
        File(grokSessionFolder(home, id)).parent.path,
        id,
        status: status,
        idleRounds: idleRounds,
      );

  /// Writes [session]'s file [name] as Grok keeps it, with [text].
  Future<void> keeps(String session, String name, String text) =>
      grokKeeps(home, session, name, text);

  /// Has [session] keep the files Grok kept beside its store at [rest],
  /// one of a kit's recorded rests ([grokRest]).
  Future<void> keepsAsAt(String session, Map<String, Object?> rest) =>
      grokKeepsAsAt(home, session, rest);

  /// The transcript the server wrote for [session], its lines in order.
  List<String> linesOf(String session) => _lines(mirrors.fileOf(session));

  /// [session]'s transcript lines as its mirror has written them whole, for
  /// a wait that reads them while it writes: a line it is still writing,
  /// the file's last with no newline yet, left out (S541; mechanics only).
  List<String> wholeLinesOf(String session) {
    final file = File(mirrors.fileOf(session));
    if (!file.existsSync()) return const [];
    final bytes = file.readAsBytesSync();
    return const LineSplitter().convert(
      utf8.decode(bytes.sublist(0, bytes.lastIndexOf(10) + 1)),
    );
  }

  /// The server's own lines for [session], its rest lines, in order.
  List<String> restLinesOf(String session) =>
      _lines(mirrors.restLinesOf(session));

  static List<String> _lines(String path) {
    final file = File(path);
    return file.existsSync() ? file.readAsLinesSync() : const [];
  }
}

/// Writes [session]'s file [name] in Grok's [home] as Grok keeps it, with
/// [text] (mechanics only).
Future<void> grokKeeps(
  String home,
  String session,
  String name,
  String text,
) async {
  final file = File('${grokSessionFolder(home, session)}/$name');
  await file.create(recursive: true);
  await file.writeAsString(text);
}

/// Has [session] in Grok's [home] keep the files Grok kept beside its store
/// at [rest], one of a kit's recorded rests ([grokRest]) (mechanics only).
Future<void> grokKeepsAsAt(
  String home,
  String session,
  Map<String, Object?> rest,
) async {
  for (final MapEntry(:key, :value)
      in (rest['files']! as Map).cast<String, String>().entries) {
    await grokKeeps(home, session, key, value);
  }
}

/// Grok's recorded rest [index], its kit's `rests.jsonl`'s line: the
/// session, the state hc reported, when its messages went in, and what
/// Grok kept then beside its store.
Map<String, Object?> grokRest(int index) =>
    jsonDecode(Kit.named('grok').lines('rests.jsonl').elementAt(index))
        as Map<String, Object?>;

/// Grok's recorded rest [index] ([grokRest]) as one whose turns each made
/// one call of its model's, as a turn that calls no tool does (mechanics
/// only).
MirrorRest grokOneCallRest(int index) {
  final rest = MirrorRest.fromJson(grokRest(index))!;
  final usage = jsonDecode(rest.files['usage.json']!) as Map<String, Object?>;
  return MirrorRest(
    state: rest.state,
    kind: rest.kind,
    at: rest.at,
    started: rest.started,
    sent: rest.sent,
    runsOn: rest.runsOn,
    files: {
      ...rest.files,
      'usage.json': jsonEncode({
        'turns': [
          for (final turn in usage['turns']! as List)
            {...turn as Map, 'modelCalls': 1},
        ],
      }),
    },
  );
}

/// A turn of Grok's `usage.json`: its number, its end, the model it ran
/// on, its model's calls and their input tokens.
typedef GrokUsageTurn = ({
  int number,
  DateTime ended,
  String model,
  int calls,
  int tokens,
});

/// Grok's `usage.json` as Grok writes it, ending [turns], in order
/// (mechanics only).
String grokUsage(List<GrokUsageTurn> turns) => jsonEncode({
  'turns': [
    for (final turn in turns)
      {
        'turnNumber': turn.number,
        'endedAt': turn.ended.toUtc().toIso8601String(),
        'primaryModelId': turn.model,
        'modelCalls': turn.calls,
        'inputTokens': turn.tokens,
      },
  ],
});

/// Grok's recorded first session, whose store its kit keeps after its
/// first turn (`turn`) and its second (`image`).
const grokRecordedSession = '8cd064c0-d6b0-4345-8351-548bfd753347';

/// Grok's transcript as the server writes it (GrokMirror) for its recorded
/// first turn, made one call of its model's, as a turn that calls no tool
/// is: its reader's lines, as its kit recorded them, what its session runs
/// on aside, then the server's own at that turn's rest (mechanics only).
List<String> grokOneCallTurn() => [
  for (final line in Kit.named('grok').lines('transcripts/turn.jsonl'))
    if (!line.contains('"grok":') && !line.contains('"runsOn"')) line,
  ...const GrokMirror().linesFor(
    grokRecordedSession,
    written: const [],
    rest: grokOneCallRest(1),
  ),
];

/// Grok's recorded second turn's lines, as its kit recorded them: two calls
/// of its model's, which tell no context (mechanics only).
List<String> grokTwoCallTurn() =>
    Kit.named('grok').lines('transcripts/image.jsonl').toList();

/// Its reader's line of what its session runs on, [model], with the
/// [context] its store names, where it names one.
String grokRunsOn(String model, {String? context}) => jsonEncode({
  'type': 'runsOn',
  'id': 'runsOn',
  'model': model,
  'context': ?context,
});
