import 'package:clock/clock.dart';

import '../backend/fake_backend.dart';
import 'demo_world.dart';

/// The backend a demo runs on (phone.md, *A demo*; A382's map, §3): the
/// app's fake, holding the demo's world as the clock gives it when the
/// demo opens, and taking what you do as the fake takes it, in memory. It
/// starts nothing outside the phone. Claude and Codex are its agents, Grok
/// none, as its sign-in can't end in a demo; it has no machine, its band
/// standing where the machine's figures would.
class DemoBackend extends FakeBackend {
  /// The demo on its world as [clock] reads the time now.
  DemoBackend({Clock clock = const Clock()}) : this._(clock, clock.now());

  DemoBackend._(Clock clock, DateTime now) : this._on(DemoWorld.at(now), clock);

  DemoBackend._on(DemoWorld world, Clock clock)
    : super(
        chats: world.chats,
        threads: world.threads,
        projects: DemoWorld.projects,
        decisions: world.decisions,
        decisionViews: world.decisionViews,
        pages: [world.welcomePage],
        pageViews: {DemoWorld.welcomePageId: world.welcomeView},
        pageFiles: world.pageFiles,
        captures: {
          for (final MapEntry(:key, value: paint) in DemoWorld.captures.entries)
            key: paint(),
        },
        clock: clock,
        described: FakeAgents.all,
      );
}
