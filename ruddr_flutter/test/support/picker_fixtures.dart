import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show agentModelsOf;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'agents.dart' show grok;
import 'app.dart';
import 'fixtures.dart';

/// Design page 12, the agent's card (design/picker/index.html): Design
/// pages, kestrel's coordinator on Claude running Opus · max, with the rail's
/// other rows, as the page draws them at 16:13 on 12 November 2026. The
/// words are the drawing's.
abstract final class PickerPage {
  /// When the page is drawn: the phone's status bar says 16:13.
  static final now = DateTime(2026, 11, 12, 16, 13);

  /// Design pages at rest, at its terminal.
  static final designPages = Chat(
    id: const ChatId(3),
    name: 'Design pages',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    agentId: 't3',
    word: 'idle',
    role: 'coordinator',
    runsOn: const RunsOn('Opus', 'max'),
    latest: 'On it: round 2 of the picker.',
    latestAt: DateTime(2026, 11, 12, 16, 12),
    seed: 'aa53',
  );

  /// Design pages at rest on [kind]'s agent, running on [runsOn] (L383),
  /// none where its session named none yet.
  static Chat on(AgentKind kind, RunsOn? runsOn) => Chat(
    id: designPages.id,
    name: designPages.name,
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    agentId: 't3',
    kind: kind,
    word: 'idle',
    role: 'coordinator',
    runsOn: runsOn,
    latest: designPages.latest,
    latestAt: designPages.latestAt,
    seed: designPages.seed,
  );

  /// Design pages at rest on Grok, running Grok 4.7 · high (L383).
  static final onGrok = on(grok.kind, const RunsOn('Grok 4.7', 'high'));

  /// Design pages at work, drawing the map's cells since 16:12:31, as the
  /// page's wait state draws it.
  static final working = designPages.copyWith(
    state: AgentState.working,
    word: 'working',
    status: "Drawing the map's cells",
    since: DateTime(2026, 11, 12, 16, 12, 31),
  );

  /// The rail's other rows.
  static final others = [
    Chat(
      id: const ChatId(12),
      name: 'Review S73',
      project: Projects.kestrel.name,
      projectId: Projects.kestrel.id,
      palette: Projects.kestrel.palette,
      folder: Projects.kestrel.folder,
      latest: 'Two findings, both in the retry path',
      latestAt: DateTime(2026, 11, 12, 15, 50),
      seed: 'akq2',
    ),
    Chat(
      id: const ChatId(13),
      name: 'Sync v2',
      project: Projects.pebbleSync.name,
      projectId: Projects.pebbleSync.id,
      palette: Projects.pebbleSync.palette,
      folder: Projects.pebbleSync.folder,
      latest: 'Conflict resolution is in re-review',
      latestAt: DateTime(2026, 11, 12, 15, 44),
      seed: 'aqx7',
    ),
    Chat(
      id: const ChatId(14),
      name: 'Search',
      project: Projects.larch.name,
      projectId: Projects.larch.id,
      palette: Projects.larch.palette,
      folder: Projects.larch.folder,
      latest: 'Two layouts are ready',
      latestAt: DateTime(2026, 11, 12, 13, 2),
      seed: 'a24a',
    ),
  ];

  /// Design pages' thread.
  static final thread = <ThreadItem>[
    YourMessage(
      id: 'picker-1',
      at: DateTime(2026, 11, 12, 16, 2),
      text: 'Keep the model out of sight until I want it.',
    ),
    AgentMessage(
      id: 'picker-2',
      at: DateTime(2026, 11, 12, 16, 3),
      text: 'Round 2 puts it with the agent: its avatar opens its card.',
    ),
  ];

  /// A backend with [chat] in Design pages' place among the rail's rows,
  /// with its thread, at the page's time.
  static FakeBackend backend(Chat chat) => FakeBackend(
    chats: [chat, ...others],
    threads: {chat.id: thread},
    clock: drawingClock(now),
  );
}

/// Grok's list when it marks [model] by [id] and names no default effort.
AgentModels grokPickerDefault({required String model, required String id}) =>
    agentModelsOf(
      wire.AgentModels(
        agent: wire.AgentKind.grok,
        models: ['Composer', '4.7 256k'],
        ids: ['composer-2.5', 'grok-4.7[context=256k]'],
        efforts: ['low', 'medium', 'high'],
        ownModel: model,
        ownModelId: id,
      ),
    );
