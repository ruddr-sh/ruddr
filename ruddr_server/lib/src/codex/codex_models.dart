import '../agents/model_part.dart';
import '../agents/shortcut_part.dart' show objectsIn, textIn;
import '../machine/provider_accounts.dart';
import 'codex_usage.dart';

/// Codex's models (L274; other-agents.md, *Models from the agent*; probed
/// on 0.169): the app server its account's read runs (CodexAccount), which
/// starts no thread, answers `model/list` with each model by its `model`,
/// else its `id`, and its `displayName`, with the efforts its
/// `supportedReasoningEfforts` name, `max` and `ultra` where it takes them.
/// The one whose `isDefault` is true is the model it starts on with none
/// named, and each one's `defaultReasoningEffort` the effort it starts at
/// (S743). A list longer than a page names the next by its `nextCursor`.
final class CodexModels extends ModelPart {
  const CodexModels();

  @override
  List<String> get flags => CodexAccount.readFlags;

  @override
  Future<ReadList> read(AccountTalk talk, {String? home}) async {
    await CodexAccount.initialize(talk);
    final models = <ReadModel>[];
    final efforts = <String, String>{};
    String? byDefault;
    String? cursor;
    do {
      final page = await talk.call('model/list', {'cursor': ?cursor});
      final listed = page['data'];
      if (listed is! List) {
        throw AccountException('Codex\'s model/list lists no models');
      }
      for (final model in objectsIn(listed)) {
        if (textIn(model['model']) ?? textIn(model['id']) case final id?) {
          models.add((
            id: id,
            name: textIn(model['displayName']) ?? id,
            efforts: [
              for (final effort in objectsIn(
                model['supportedReasoningEfforts'],
              ))
                ?textIn(effort['reasoningEffort']),
            ],
          ));
          if (model['isDefault'] == true) byDefault ??= id;
          if (textIn(model['defaultReasoningEffort']) case final effort?) {
            efforts[id] ??= effort;
          }
        }
      }
      cursor = textIn(page['nextCursor']);
    } while (cursor != null);
    return (
      models: eachModelOnce(models),
      defaults: (model: byDefault, efforts: efforts),
    );
  }
}
