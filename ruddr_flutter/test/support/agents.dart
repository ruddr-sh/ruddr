import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

/// A third agent, as a server's registry would describe one (A147): its
/// name, its program and its own mark, a ring, and none of what an agent
/// may lack: no Allow? hook, so its permission's screen is forwarded.
const plover = AgentDescriptor(
  kind: AgentKind('plover'),
  name: 'Plover',
  program: 'Plover CLI',
  mark: ploverMark,
);

/// Plover's mark: a ring on a 24-unit grid.
const ploverMark =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '<path d="M12 2a10 10 0 1 0 0 20a10 10 0 1 0 0-20Z'
    'm0 4a6 6 0 1 1 0 12a6 6 0 1 1 0-12Z"/></svg>';

/// The fake's server describing Claude, Codex and Plover, in that order.
const withPlover = Agents([FakeAgents.claude, FakeAgents.codex, plover]);
