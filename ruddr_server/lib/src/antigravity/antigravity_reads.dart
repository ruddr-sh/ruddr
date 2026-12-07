import '../agents/effort_slugs.dart';
import '../transcripts/adapter.dart' show entryTime, jsonObject, stringOf;
import '../transcripts/chat_tokens.dart';
import '../transcripts/launch_reads.dart';
import 'antigravity_adapter.dart' show AntigravityAdapter;

/// The choices an Antigravity conversation's transcript names it ran with
/// (S259; launchNamedIn): the model its newest step of its model's ran on,
/// by its slug, with its effort where the slug names one
/// ([EffortSlugs.split]), as its adapter reads it. It names no permission
/// mode.
final class AntigravityChoices implements ChoicesReader {
  ({String model, String? effort})? _ranOn;

  @override
  LaunchChoices? take(String line) {
    if (!line.contains('"PLANNER_RESPONSE"')) return null;
    final json = jsonObject(line);
    if (json?['type'] != 'PLANNER_RESPONSE') return null;
    final slug = stringOf(json?['model']);
    if (slug == null || slug.isEmpty) return null;
    _ranOn = EffortSlugs.split(slug);
    return named;
  }

  @override
  LaunchChoices get named => (
    model: _ranOn?.model,
    effort: _ranOn?.effort,
    permissionMode: null,
  );
}

/// What a step of Antigravity's model (S259; AntigravityAdapter) tells of
/// its request (S357): the tokens it sent, those its cache gave, and its
/// output, together, keyed by its step's id; null for any other line, or
/// a step that counts none.
LineTokens? antigravityTokens(String line) {
  if (!line.contains('"PLANNER_RESPONSE"')) return null;
  final json = jsonObject(line);
  final step = json?['step_index'];
  final created = stringOf(json?['created_at']);
  if (json?['type'] != 'PLANNER_RESPONSE' || step is! int || created == null) {
    return null;
  }
  final usage = AntigravityAdapter.usageOf(json!);
  final tokens = usage == null ? 0 : usage.input + usage.output;
  if (tokens <= 0) return null;
  return RequestRead(
    key: AntigravityAdapter.idOf(created, step),
    at: entryTime(created),
    tokens: tokens,
  );
}
