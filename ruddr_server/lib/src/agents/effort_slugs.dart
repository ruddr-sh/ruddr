import 'no_effort.dart';

/// The models of an agent whose slugs name a model and its effort in one
/// (S259; other-agents.md, Models from the agent), the effort a suffix of
/// the model's: Antigravity's, as `agy models` lists them
/// (`gemini-3.8-flash-low`). Its launch takes the slug; Ruddr keeps the
/// model and its effort apart, as it does for every agent, and joins them
/// here.
abstract final class EffortSlugs {
  /// The efforts a slug's suffix may name, as their lists name them.
  static const efforts = ['none', 'low', 'medium', 'high', 'xhigh', 'max'];

  /// The slug of [model] at [effort]: the model's own with none, as for a
  /// model that takes none ([noEffort]), else the effort its suffix.
  static String slugOf(String model, String? effort) {
    if (effort == null || effort == noEffort) return model;
    return '$model-$effort';
  }

  /// The model and the effort [slug] names: its effort the suffix that is
  /// one of [efforts], else none, the model the slug whole.
  static ({String model, String? effort}) split(String slug) {
    final cut = slug.lastIndexOf('-');
    if (cut > 0) {
      final effort = slug.substring(cut + 1);
      if (efforts.contains(effort)) {
        return (model: slug.substring(0, cut), effort: effort);
      }
    }
    return (model: slug, effort: null);
  }
}
