import '../machine/provider_accounts.dart';
import 'effort_slugs.dart';
import 'shortcut_part.dart' show textIn;

/// One model as its agent lists it (L274; other-agents.md, *Models from
/// the agent*): the id its launch takes, the name it gives it, and the
/// efforts it takes, none for a model that takes none.
typedef ReadModel = ({String id, String name, List<String> efforts});

/// How an agent is asked for its models (L274; other-agents.md, *Models
/// from the agent*; AgentProgram.models): its own program, run headless in
/// a folder of the reads' own, asked once for its list, each model with its
/// own efforts. Claude's is ClaudeModels, Codex's CodexModels and
/// Antigravity's AntigravityModels.
abstract base class ModelPart {
  const ModelPart();

  /// The flags after its program for the read.
  List<String> get flags;

  /// Whether its program speaks JSON lines (AccountTalk), as Claude's and
  /// Codex's do; else it prints its list as text, as Antigravity's does,
  /// and its recording keeps each line as printed.
  bool get speaksJson => true;

  /// Its models, as it answers [talk], each once, by its id, the first
  /// kept, in the order it gives them.
  ///
  /// Throws [AccountException] when it fails or answers no list.
  Future<List<ReadModel>> read(AccountTalk talk);
}

/// Each of [models] once, by its id, the first kept.
List<ReadModel> eachModelOnce(Iterable<ReadModel> models) {
  final seen = <String>{};
  return [
    for (final model in models)
      if (seen.add(model.id)) model,
  ];
}

/// The models a list of slugs names, as Antigravity's `agy models` prints
/// them: each slug its model's, with the
/// effort its suffix names ([EffortSlugs.split]), one model for all the
/// slugs of its efforts, in the order its first comes, its efforts in
/// their scale's order ([EffortSlugs.efforts]). A slug with no effort is a
/// model that takes none of its own.
List<ReadModel> modelsOfSlugs(Iterable<String> slugs) {
  final efforts = <String, Set<String>>{};
  for (final slug in slugs) {
    final (:model, :effort) = EffortSlugs.split(slug);
    final each = efforts[model] ??= {};
    if (effort != null) each.add(effort);
  }
  return [
    for (final MapEntry(key: model, value: taken) in efforts.entries)
      (
        id: model,
        name: model,
        efforts: [
          for (final effort in EffortSlugs.efforts)
            if (taken.contains(effort)) effort,
        ],
      ),
  ];
}

/// [value] as a list of texts, those of a list that are some.
List<String> textsIn(Object? value) => [
  if (value is List)
    for (final each in value) ?textIn(each),
];
