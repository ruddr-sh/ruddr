import 'support/contract.dart';
import 'support/kit.dart';

/// Cursor's contract (S187; other-agents.md, Contract tests): the suite
/// every agent runs, on Cursor's recorded kit.
void main() => contract(Kit.named('cursor'));
