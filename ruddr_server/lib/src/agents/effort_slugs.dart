import 'no_effort.dart';

/// The models of an agent whose slugs name a model and its effort in one
/// (S187, S259; other-agents.md, Models from the agent), the effort a
/// suffix of the model's: Cursor's, as `agent models` lists them
/// (`gpt-5.6-luna-low`), a fast one's after it (`gpt-5.6-luna-low-fast`),
/// and Antigravity's, as `agy models` lists them (`gemini-3.8-flash-low`).
/// Their launch takes the slug; Ruddr keeps the model and its effort apart,
/// as it does for every agent, and joins them here.
abstract final class EffortSlugs {
  /// The efforts a slug's suffix may name, as their lists name them.
  static const efforts = ['none', 'low', 'medium', 'high', 'xhigh', 'max'];

  /// The suffix of a fast one, after its effort.
  static const _fast = '-fast';

  /// The slug of [model] at [effort]: the model's own with none, as for a
  /// model that takes none ([noEffort]), else the effort its suffix, before
  /// a fast one's.
  static String slugOf(String model, String? effort) {
    if (effort == null || effort == noEffort) return model;
    if (model.endsWith(_fast)) {
      return '${model.substring(0, model.length - _fast.length)}-$effort$_fast';
    }
    return '$model-$effort';
  }

  /// The model and the effort [slug] names: its effort the suffix that is
  /// one of [efforts], else none, the model the slug whole.
  static ({String model, String? effort}) split(String slug) {
    final fast = slug.endsWith(_fast) && slug.length > _fast.length;
    final base = fast ? slug.substring(0, slug.length - _fast.length) : slug;
    final cut = base.lastIndexOf('-');
    if (cut > 0) {
      final effort = base.substring(cut + 1);
      if (efforts.contains(effort)) {
        return (
          model: '${base.substring(0, cut)}${fast ? _fast : ''}',
          effort: effort,
        );
      }
    }
    return (model: slug, effort: null);
  }
}
