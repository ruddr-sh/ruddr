import 'support/contract.dart';
import 'support/kit.dart';
import 'support/work.dart';

/// Codex's contract (S179; other-agents.md, Contract tests): the suite
/// every agent runs, and that of its work (S850), on Codex's recorded kit.
void main() {
  contract(Kit.named('codex'));
  workContract(Kit.named('codex'));
}
