import 'support/contract.dart';
import 'support/kit.dart';

/// Antigravity's contract (S259; other-agents.md, Contract tests): the
/// suite every agent runs, on Antigravity's recorded kit.
void main() => contract(Kit.named('antigravity'));
