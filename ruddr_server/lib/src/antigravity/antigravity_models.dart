import '../agents/model_part.dart';
import '../machine/provider_accounts.dart';

/// Antigravity's models (L274; other-agents.md, *Models from the agent*;
/// probed on 1.5.22): `agy models` prints each slug its `--model` takes and
/// its name, `<slug>\t<name>`, a line each, after `Fetching available
/// models...` on its error output. Each model's efforts are in its slugs'
/// suffixes, one slug for each, as `gemini-4-hydrogen-high`
/// ([modelsOfSlugs]); its model is the slug without them, as its launch
/// puts its effort after it. It marks no default of its own (S743).
final class AntigravityModels extends ModelPart {
  const AntigravityModels();

  @override
  List<String> get flags => const ['models'];

  @override
  bool get speaksJson => false;

  /// A model's line: its slug, then a tab and its name.
  static final _line = RegExp(r'^(\S+)\t\S');

  @override
  Future<ReadList> read(AccountTalk talk, {String? home}) async {
    final slugs = [
      for (final line in await talk.printed())
        if (_line.firstMatch(line) case final match?) match[1]!,
    ];
    if (slugs.isEmpty) {
      throw AccountException('Antigravity\'s agy models listed no model');
    }
    return (models: modelsOfSlugs(slugs), defaults: noDefaults);
  }
}
