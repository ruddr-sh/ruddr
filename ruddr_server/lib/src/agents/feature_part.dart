import 'left_out.dart';

/// How an agent's own program is asked which of the features its launches
/// turn off it has (S631; AgentProgram.features), a role's and Ruddr's own
/// (L661), for one that refuses to start on a name it doesn't know, as
/// Codex does. Codex's is CodexFeatures.
abstract base class FeaturePart {
  const FeaturePart();

  /// The features [leftOut]'s role has a launch turn off, as its flags name
  /// them, each once.
  List<String> namesIn(LeftOut leftOut);

  /// The features Ruddr itself has a launch turn off, whatever its role
  /// says (LeftOut.byRuddr; L661). [acrossLogins] says its session may have
  /// been made on another of its agent's subscriptions than the one it
  /// launches on (S572): true once its agent has, or has had, one besides
  /// Main.
  List<String> byRuddr({required bool acrossLogins});

  /// The flags after its program that have it take [names] as a launch
  /// does, then end, starting no session and asking no service.
  List<String> flagsFor(List<String> names);

  /// The name [errors], what it wrote to stderr as it refused those flags,
  /// says it doesn't know; null when they name none.
  String? unknownIn(String errors);
}
