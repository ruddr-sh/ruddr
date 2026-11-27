import '../transcripts/adapter.dart' show jsonObject, stringOf;
import '../transcripts/chat_work.dart';
import '../transcripts/launch_reads.dart';
import 'cursor_models.dart';

/// The choices a Cursor chat's transcript names it ran with (S187;
/// launchNamedIn): its `runsOn` line's model, the one its chat last ran
/// on, when its slug names its effort too ([CursorModels.split]), as its
/// adapter reads it. It names no permission mode.
final class CursorChoices implements ChoicesReader {
  ({String model, String? effort})? _runsOn;

  @override
  LaunchChoices? take(String line) {
    if (!line.contains('"runsOn"')) return null;
    final json = jsonObject(line);
    if (json?['type'] != 'runsOn') return null;
    final runsOn = CursorModels.split(stringOf(json?['model']) ?? '');
    if (runsOn.effort == null) return null;
    _runsOn = runsOn;
    return named;
  }

  @override
  LaunchChoices get named => (
    model: _runsOn?.model,
    effort: _runsOn?.effort,
    permissionMode: null,
  );
}

/// The commands a Cursor agent left running in the background: none read
/// yet (S187), as its reader's lines don't say which of its shell's calls
/// went on past their turn.
final class CursorCommands extends BackgroundReader {
  CursorCommands(String path) : super(path, _NoCommands());
}

final class _NoCommands extends TranscriptScan {
  static final _needles = ScanNeedles(['\u0000']);

  @override
  Iterable<BackgroundCommand> get commands => const [];

  @override
  ScanNeedles get needles => _needles;

  @override
  void read(String line) {}
}

/// What [line] of a Cursor chat's transcript tells of its work (S130):
/// nothing read yet (S187), as its reader's lines name no file a call
/// wrote.
LineWork? cursorWork(String line) => null;
