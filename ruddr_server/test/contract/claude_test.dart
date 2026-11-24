import 'support/contract.dart';
import 'support/kit.dart';

/// Claude's contract (S179; other-agents.md, Contract tests): the suite
/// every agent runs, on Claude's recorded kit.
void main() => contract(Kit.named('claude'));
