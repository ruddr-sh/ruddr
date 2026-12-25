import '../agents/agent_program.dart';

/// The step Claude Code's screen shows it on while it works and none of its
/// calls runs (S699's probe, on 2.1.358), by its working row, the line over
/// its box with its moving mark and a word that ends in "…", as
/// "✻ Pondering… (3s · ↓ 45 tokens · thinking with low effort)":
///
/// - it stands while Claude waits for its model, thinks, or writes a call;
/// - it's gone while a message streams, its words the last on the screen;
/// - it says "running Stop hook" once that message is whole, which its
///   transcript holds only after those hooks;
/// - it says "Compacting conversation…" through a compaction.
///
/// A turn's own end, "✻ Worked for 6s · done 4:22 PM", stays on the screen
/// and is no such row: it has no "…".
final class ClaudeStep {
  const ClaudeStep();

  static final _row = RegExp(r'^[·✢✳✶✻✽*] [^…]+…');

  /// The step [screen], as hc reads it, shows.
  AgentStep on(String screen) {
    final row = screen.split('\n').where(_row.hasMatch).lastOrNull;
    return switch (row) {
      null => AgentStep.message,
      final row when row.contains('Compacting conversation') =>
        AgentStep.compaction,
      final row when row.contains('running Stop hook') => AgentStep.message,
      _ => AgentStep.none,
    };
  }
}
