import '../agents/model_part.dart';
import '../agents/shortcut_part.dart' show objectsIn, textIn;
import '../machine/provider_accounts.dart';
import 'claude_usage.dart';

/// Claude Code's models (L274; other-agents.md, *Models from the agent*;
/// probed on 2.1.332): the headless Claude its account's read runs
/// (ClaudeAccount), which saves no session and is sent no message, answers
/// `initialize` with its `models`. Each is the model its `resolvedModel`
/// names, else its `value`, as its launch takes it, by its `displayName`,
/// with its `supportedEffortLevels`, none where it lists none, as Haiku 4.5
/// does. Its `default` and its aliases, `opus` and the others, resolve to a
/// model it lists by them: each model is listed once, the first kept.
final class ClaudeModels extends ModelPart {
  const ClaudeModels();

  @override
  List<String> get flags => ClaudeAccount.readFlags;

  /// Claude takes its family's word for its latest, as `opus` for
  /// `claude-opus-*`, as its own list names each (L521).
  @override
  String? latestNameOf(String family) => _family.firstMatch(family)?.group(1);

  static final _family = RegExp(r'^claude-([a-z]+)-\*$');

  @override
  Future<List<ReadModel>> read(AccountTalk talk, {String? home}) async {
    final initialized = await talk.control('initialize', {});
    final listed = initialized['models'];
    if (listed is! List) {
      throw AccountException('Claude\'s initialize lists no models');
    }
    return eachModelOnce([
      for (final model in objectsIn(listed))
        if (textIn(model['resolvedModel']) ?? textIn(model['value'])
            case final id?)
          (
            id: id,
            name: textIn(model['displayName']) ?? id,
            efforts: textsIn(model['supportedEffortLevels']),
          ),
    ]);
  }
}
