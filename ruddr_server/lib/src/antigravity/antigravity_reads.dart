import '../agents/effort_slugs.dart';
import '../transcripts/adapter.dart' show jsonObject, stringOf;
import '../transcripts/launch_reads.dart';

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
