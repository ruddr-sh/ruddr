import 'support/contract.dart';
import 'support/kit.dart';

/// Grok's contract (S317; other-agents.md, Contract tests): the suite
/// every agent runs, on Grok's recorded kit.
void main() => contract(Kit.named('grok'));
