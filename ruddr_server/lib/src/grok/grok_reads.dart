import '../agents/settings_file.dart';
import '../transcripts/entry.dart';
import '../transcripts/launch_reads.dart';
import 'grok_adapter.dart';

/// The choices a Grok session's transcript names it ran with (S317;
/// launchNamedIn), from its end: what its session runs on, its newest
/// `runs_on` line's model and effort (GrokMirror), a pick's too, as its
/// adapter reads it. It names no permission mode.
final class GrokChoices implements ChoicesReader {
  ({String model, String effort})? _runsOn;

  @override
  LaunchChoices? take(String line) {
    if (!line.contains('"grok":"runs_on"')) return null;
    if (const GrokAdapter().parse(line) case RunsOnEntry(
      :final model,
      :final effort,
    )) {
      _runsOn = (model: model, effort: effort);
      return named;
    }
    return null;
  }

  @override
  LaunchChoices get named => (
    model: _runsOn?.model,
    effort: _runsOn?.effort,
    permissionMode: null,
  );
}

/// Grok's own settings (S98, S317): its default model and effort are read
/// with its models (S318); until then none, and a launch with no model
/// runs on its default as its settings name it. Its window comes with its
/// models too.
final class GrokSettings implements AgentSettings {
  const GrokSettings();

  @override
  ({String? model, String? effort}) get named => (model: null, effort: null);

  @override
  int? windowOf(String? model) => null;
}
