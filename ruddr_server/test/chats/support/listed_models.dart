import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../transcripts/support/fixtures.dart';

/// A model Claude's list names: its id, its name and its efforts.
typedef ListedClaude = ({String id, String name, List<String> efforts});

/// Claude's own list (L274; S568), a stand-in Claude replaying its kit's
/// recording of the models it lists, from a scratch copy, which [names]
/// rewrites with more, as Claude's next version lists them, and the reads
/// that ask it (mechanics only).
final class ClaudeListing {
  ClaudeListing._(this._recording, this.reads);

  final String _recording;

  /// The reads that ask the stand-in, Claude's as the server's are.
  final ModelReads reads;

  /// The kit's recording of Claude's models, as it lists them.
  static final _kit = File('test/contract/kits/claude/models.jsonl');

  /// The stand-in, replaying the kit's list as it was recorded, read once.
  static Future<ClaudeListing> start() async {
    final recording = '${(await scratchFolder()).path}/models.jsonl';
    await _kit.copy(recording);
    final reads = ModelReads(
      programs: {AgentKind.claude: _replaying(recording)},
    );
    addTearDown(reads.close);
    await reads.read(AgentKind.claude);
    return ClaudeListing._(recording, reads);
  }

  /// Has Claude list [more] after the kit's models, as a new version of it
  /// does, and reads its list again, as the server does when its version
  /// moves: the reads tell what changed.
  Future<void> names(List<ListedClaude> more) async {
    final lines = [
      for (final line in await _kit.readAsLines())
        switch (jsonDecode(line)) {
          {'out': final String out} => jsonEncode({
            'out': jsonEncode(_withMore(jsonDecode(out), more)),
          }),
          _ => line,
        },
    ];
    await File(_recording).writeAsString('${lines.join('\n')}\n');
    await reads.read(AgentKind.claude);
  }

  /// [answer], Claude's answer to `initialize`, its models followed by
  /// [more].
  static Object? _withMore(Object? answer, List<ListedClaude> more) {
    if (answer case {
      'response': {'response': {'models': final List<Object?> models}},
    }) {
      models.addAll([
        for (final (:id, :name, :efforts) in more)
          {
            'value': id,
            'resolvedModel': id,
            'displayName': name,
            'supportsEffort': true,
            'supportedEffortLevels': efforts,
          },
      ]);
    }
    return answer;
  }

  /// The player's program (play_process.dart) replaying [recording], as
  /// the start of a command line the reads add their flags to, played for
  /// the flags it was recorded with, as Player.programTaking plays a kit's.
  static List<String> _replaying(String recording) => [
    '/bin/sh',
    '-c',
    "exec '${Platform.resolvedExecutable}' "
        "'${Directory.current.path}/test/contract/support/play_process.dart' "
        "'$recording' --argv \"\$@\"",
    'replaying',
  ];
}
