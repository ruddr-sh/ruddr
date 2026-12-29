import '../machine/provider_accounts.dart';
import 'effort_slugs.dart';
import 'shortcut_part.dart' show textIn;

/// One model as its agent lists it (L274; other-agents.md, *Models from
/// the agent*): the id its launch takes, the name it gives it, and the
/// efforts it takes, none for a model that takes none.
typedef ReadModel = ({String id, String name, List<String> efforts});

/// What an agent's list says it starts on with nothing named (S743;
/// picker.md, *A new chat*): the [model] it marks its default, by its id,
/// null where it marks none it lists; and the effort each model starts at
/// by itself, by the model's id, none for a model it names none for.
typedef ListedDefaults = ({String? model, Map<String, String> efforts});

/// The defaults of a list that names none, as Antigravity's.
const ListedDefaults noDefaults = (model: null, efforts: {});

/// An agent's list as its part reads it: its models, and its defaults.
typedef ReadList = ({List<ReadModel> models, ListedDefaults defaults});

/// How an agent is asked for its models (L274; other-agents.md, *Models
/// from the agent*; AgentProgram.models): its own program, run headless in
/// a folder of the reads' own, asked once for its list, each model with its
/// own efforts. Claude's is ClaudeModels, Codex's CodexModels,
/// Antigravity's AntigravityModels and Grok's GrokModels.
abstract base class ModelPart {
  const ModelPart();

  /// The flags after its program for the read.
  List<String> get flags;

  /// The files its read reads in its home besides its program's answer,
  /// by their paths there, as Grok's model cache: a live run keeps them
  /// with its answer (tool/live/models.dart). None for an agent whose
  /// answer holds all.
  List<String> get readsInHome => const [];

  /// Whether its program speaks JSON lines (AccountTalk), as Claude's and
  /// Codex's do; else it prints its list as text, as Antigravity's does,
  /// and its recording keeps each line as printed.
  bool get speaksJson => true;

  /// The name its agent takes for the latest model of [family], as
  /// models.yaml names a family (`claude-opus-*`; L521), by itself, with no
  /// list read: what a launch from that family's tab passes while its list
  /// was never read. Null for an agent that takes no such name, whose
  /// launch waits for its list ([ModelLists.settled]).
  String? latestNameOf(String family) => null;

  /// Its models, as it answers [talk], each once, by its id, the first
  /// kept, in the order it gives them, and what its answer says of its
  /// defaults; with what its program keeps of them in [home], its own
  /// folder, where it keeps their efforts apart from its answer, as Grok's
  /// model cache.
  ///
  /// Throws [AccountException] when it fails or answers no list.
  Future<ReadList> read(AccountTalk talk, {String? home});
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
