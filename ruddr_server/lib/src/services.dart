import 'agents/agent_service.dart';
import 'transcripts/transcript_service.dart';

/// The services the endpoints share, set up by `run` (lib/server.dart), or
/// by a test.
abstract final class CommandServices {
  static AgentService? _agents;

  /// The agents. Throws [StateError] before `run` set it up.
  static AgentService get agents =>
      _agents ?? (throw StateError('the agent service is not running'));

  static set agents(AgentService? service) => _agents = service;

  static TranscriptService? _transcripts;

  /// The chats' transcripts. Throws [StateError] before `run` set it up.
  static TranscriptService get transcripts =>
      _transcripts ??
      (throw StateError('the transcript service is not running'));

  static set transcripts(TranscriptService? service) => _transcripts = service;
}
