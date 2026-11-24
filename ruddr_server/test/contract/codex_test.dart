import 'support/contract.dart';
import 'support/kit.dart';

/// Codex's contract (S179; other-agents.md, Contract tests): the suite
/// every agent runs, on Codex's recorded kit.
void main() => contract(Kit.named('codex'));
