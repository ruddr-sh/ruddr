import '../agents/settings_file.dart';

/// Antigravity's own settings (S98, S259), `settings.json` in its home:
/// they name its default model by its name alone, "Gemini 3.8 Flash
/// (Low)", which no launch takes, and give no context window, so none is
/// read: a launch with no model runs on its default as its settings name
/// it.
final class AntigravitySettings implements AgentSettings {
  const AntigravitySettings();

  @override
  String? get path => null;

  @override
  String? get model => null;

  @override
  String? effortOf(String? model) => null;

  @override
  int? windowOf(String? model) => null;
}
