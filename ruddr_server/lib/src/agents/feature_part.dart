import 'left_out.dart';

/// How an agent's own program is asked which of the features a role turns
/// off it has (S631; AgentProgram.features), for one that refuses to start
/// on a name it doesn't know, as Codex does. Codex's is CodexFeatures.
abstract base class FeaturePart {
  const FeaturePart();

  /// The features [leftOut] has a launch turn off, as its flags name them,
  /// each once.
  List<String> namesIn(LeftOut leftOut);

  /// The flags after its program that have it take [names] as a launch
  /// does, then end, starting no session and asking no service.
  List<String> flagsFor(List<String> names);

  /// The name [errors], what it wrote to stderr as it refused those flags,
  /// says it doesn't know; null when they name none.
  String? unknownIn(String errors);
}
