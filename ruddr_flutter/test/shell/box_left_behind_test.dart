import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/call_connections.dart' show CallConnections;
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionId;
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/composer.dart'
    show composerDraftsProvider;
import 'package:ruddr_flutter/src/shell/draft_sync.dart';
import 'package:ruddr_flutter/src/shell/kept_boxes.dart' show PlaceBox;
import 'package:ruddr_flutter/src/shell/note_boxes.dart';
import 'package:ruddr_flutter/src/shell/sent_once.dart'
    show serverKeepsUpProvider;

import '../support/iroh.dart' show until;
import '../support/local_servers.dart';
import '../support/phone_network.dart';

// What you typed in a box as its save was on its way in a connection that then
// went (A638): the box is saved again by itself, once, through the app's own
// client, its streams and its reach, to a server on the loopback. With its
// network gone the save is cut before the PC is back, and on another network
// after it.

/// A PC that keeps one box's words, through its restarts, the last typed of two
/// where a save says when that was. A save it [loses] never gets there: it has
/// the words from before. It tells [told] alone, with the words it has, as the
/// phone's streams open.
final class _Keeper {
  _Keeper({required this.told});

  final wire.DraftPlace? told;

  /// The words it had, one after the other, and when the last were typed.
  final saves = <String>[];
  var _at = DateTime.now().toUtc();

  bool loses = false;
  final _lost = Completer<void>();

  /// Once a save is on its way that it never has.
  Future<void> get onItsWay => _lost.future;

  final _ends = StreamController<void>.broadcast();

  /// The next end of a phone's streams' connection.
  Future<void> get hearsTheEnd =>
      _ends.stream.first.timeout(const Duration(seconds: 20));

  final _opens = StreamController<OpenedStream>.broadcast();

  /// The next time a phone's streams open.
  Future<void> get hearsThemOpen =>
      _opens.stream.first.timeout(const Duration(seconds: 20));

  wire.ChatDraft get _draft => wire.ChatDraft(
    text: saves.lastOrNull ?? '',
    at: _at,
    version: saves.length,
  );

  late final _tells = <String, Object>{'drafts.watch': _snapshot};

  wire.DraftsEvent get _snapshot => wire.DraftsEvent(
    kind: wire.DraftsEventKind.snapshot,
    version: saves.length,
    drafts: [
      if (told case final told?) wire.PlaceDraft(place: told, draft: _draft),
    ],
  );

  Future<FakeServer> starts(int port) => fakeRuddr(
    port,
    ended: _ends.sink,
    opened: _opens.sink,
    tells: _tells,
    calls: {
      '/drafts/set': (written) => _takes(written, 'text', _draftNow),
      '/chat/setDraft': (written) => _takes(written, 'text', _draftNow),
      '/notes/setWords': (written) => _takes(
        written,
        'words',
        () => wire.NoteView(
          id: written['id']! as String,
          projectId: written['projectId']! as int,
          title: '',
          text: saves.last,
          updatedAt: _at,
          rev: saves.length,
        ).toJson(),
      ),
    },
  );

  Object? _draftNow() => _draft.toJson();

  Object? _takes(
    Map<String, Object?> written,
    String words,
    Object? Function() answer,
  ) {
    if (loses) {
      loses = false;
      _lost.complete();
      return Completer<Object?>().future;
    }
    final typed = switch (written['typedAgo']) {
      final int ago => DateTime.now().toUtc().subtract(
        Duration(milliseconds: ago),
      ),
      _ => null,
    };
    final over = written['typedOver'] as int? ?? 0;
    if (typed == null || saves.length <= over || typed.isAfter(_at)) {
      has(written[words]! as String);
    }
    return answer();
  }

  /// It has [words] now, as they're typed on it too.
  void has(String words) {
    saves.add(words);
    _at = DateTime.now().toUtc();
    _tells['drafts.watch'] = _snapshot;
  }
}

/// Ruddr on a phone over [network], with [_box] open on it, "As today." saved
/// there, and "As today, docked." typed since, its save on its way. The boxes'
/// own stream is its one stream, so that the server is heard again by the very
/// word that tells the boxes as they were.
final class _Typed {
  _Typed._(this.network, this._pc, this.pc, this._ruddr, this._box);

  /// The PC tells the phone's boxes with [told] alone among them, and says
  /// which of two was typed last where it's [asNew] as the app.
  static Future<_Typed> into(
    Object? Function(ProviderContainer ruddr) box, {
    wire.DraftPlace? told,
    bool asNew = false,
  }) async {
    final keeper = _Keeper(told: told);
    final pc = await keeper.starts(0);
    final network = PhoneNetwork();
    final api = ClientApi.at(
      Uri.parse('http://127.0.0.1:${await network.to(pc.port)}/'),
    );
    final backend = ServerBackend(api)..reach.inFront = true;
    final ruddr = ProviderContainer(
      overrides: [
        backendProvider.overrideWithValue(backend),
        serverKeepsUpProvider.overrideWithValue(asNew),
      ],
    );
    addTearDown(() {
      ruddr.dispose();
      api.close();
      backend.reach.dispose();
    });
    ruddr.listen(boxDraftsProvider, (_, _) {});
    final typed = _Typed._(network, pc, keeper, ruddr, box(ruddr));
    typed.types('As today.');
    await until(
      () => keeper.saves.isNotEmpty,
      what: 'the first words to be saved',
    );
    keeper.loses = true;
    typed.types('As today, docked.');
    typed._going.start();
    await keeper.onItsWay;
    return typed;
  }

  final PhoneNetwork network;
  final FakeServer _pc;
  final _Keeper pc;
  final ProviderContainer _ruddr;
  final Object? _box;

  /// Since what was typed last began to go.
  final _going = Stopwatch();

  void types(String words, {Object? into}) {
    _ruddr.read(composerDraftsProvider.notifier).write(into ?? _box, words);
    _ruddr.read(draftSyncProvider).typed(into ?? _box);
  }

  /// What the box shows.
  String? get words => _ruddr.read(composerDraftsProvider)[_box];

  Future<void> pcRestarts() async {
    await _pc.stop();
    await pc.starts(_pc.port);
  }

  /// Its network goes, and is back once its connections broke and [meanwhile]
  /// was done, its streams open again.
  Future<void> losesItsNetwork({void Function()? meanwhile}) async {
    final ends = pc.hearsTheEnd;
    network.goes();
    await ends;
    meanwhile?.call();
    final opens = pc.hearsThemOpen;
    network.returns();
    await opens;
  }

  /// It's on another network, as its runner tells it, what it opened before
  /// silent.
  void movesToAnother() {
    network.changes();
    _ruddr.read(backendProvider).reach.online();
  }

  /// Each save the PC has once "As today, docked." is among them and what's
  /// typed after it, "As today, at last.", and whether the former came sooner
  /// after it was typed than a save waits for its answer.
  Future<({List<String> saves, bool soon})> saves() async {
    await until(
      () => pc.saves.contains('As today, docked.'),
      what: 'the words typed since to get there',
    );
    final soon = _going.elapsed < CallConnections.callWithin;
    types('As today, at last.');
    await until(
      () => pc.saves.contains('As today, at last.'),
      what: 'the last words to get there',
    );
    return (saves: [...pc.saves], soon: soon);
  }
}

/// A new note's box, in a project on [ruddr].
Object _aNote(ProviderContainer ruddr) {
  final note = Note.newOn(const ProjectId(1));
  ruddr.read(noteSyncProvider.notifier).begins(note);
  return NoteWordsBox(note.project, note.id);
}

/// Each save the PC has, those typed as one was cut there once.
final _eachOnce = equals([
  'As today.',
  'As today, docked.',
  'As today, at last.',
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(reachLoopback);

  group(
    'Given "As today." saved in a decision\'s box on a phone, and "As today, docked." typed since, its save on its way to a PC that never has it,',
    () {
      late _Typed phone;

      setUp(() async {
        phone = await _Typed.into(
          (_) => PlaceBox(DraftPlace.decision(const DecisionId(8))),
          told: wire.DraftPlace(
            kind: wire.DraftPlaceKind.decision,
            id: 8,
            key: '',
          ),
        );
      });

      test(
        'when its network goes and is back a moment later, '
        'then the PC gets "As today, docked." once, sooner than a save waits for its answer.',
        () async {
          await phone.losesItsNetwork();

          final (:saves, :soon) = await phone.saves();

          expect(saves, _eachOnce);
          expect(soon, isTrue);
        },
      );

      test(
        'when it moves to another network, '
        'then the PC gets "As today, docked." once, sooner than a save waits for its answer.',
        () async {
          phone.movesToAnother();

          final (:saves, :soon) = await phone.saves();

          expect(saves, _eachOnce);
          expect(soon, isTrue);
        },
      );

      test(
        "when its PC's server restarts, "
        'then the PC gets "As today, docked." once, sooner than a save waits for its answer.',
        () async {
          await phone.pcRestarts();

          final (:saves, :soon) = await phone.saves();

          expect(saves, _eachOnce);
          expect(soon, isTrue);
        },
      );
    },
  );

  group(
    'Given "As today." saved in a project\'s note on a phone, by a PC as new as its Ruddr that tells it nothing of that box, and "As today, docked." typed since, its save on its way to a PC that never has it,',
    () {
      late _Typed phone;

      setUp(() async {
        phone = await _Typed.into(_aNote, asNew: true);
      });

      test(
        'when its network goes and is back a moment later, '
        'then the PC gets "As today, docked." once, sooner than a save waits for its answer.',
        () async {
          await phone.losesItsNetwork();

          final (:saves, :soon) = await phone.saves();

          expect(saves, _eachOnce);
          expect(soon, isTrue);
        },
      );

      test(
        'when it moves to another network, '
        'then the PC gets "As today, docked." once, sooner than a save waits for its answer.',
        () async {
          phone.movesToAnother();

          final (:saves, :soon) = await phone.saves();

          expect(saves, _eachOnce);
          expect(soon, isTrue);
        },
      );

      test(
        'when its network goes, "By the east door." is written there on the PC, and it is back, '
        "then the PC's stands, on the phone too.",
        () async {
          await phone.losesItsNetwork(
            meanwhile: () => phone.pc.has('By the east door.'),
          );
          await until(
            () => phone.words != 'As today, docked.',
            what: 'the phone to be told',
          );

          expect(
            (pc: phone.pc.saves.last, phone: phone.words),
            (pc: 'By the east door.', phone: 'By the east door.'),
          );
        },
      );
    },
  );

  test(
    'Given "As today." saved in a project\'s note on a phone, by a PC older than its Ruddr, and "As today, docked." typed since, its save on its way to a PC that never has it, '
    'when its network goes, "By the east door." is written there on the PC, it is back, and "Mind the crane." goes from another box, '
    "then the PC's stands there, and the phone keeps its own in the note.",
    () async {
      final phone = await _Typed.into(_aNote);

      await phone.losesItsNetwork(
        meanwhile: () => phone.pc.has('By the east door.'),
      );
      phone.types(
        'Mind the crane.',
        into: PlaceBox(DraftPlace.decision(const DecisionId(8))),
      );
      await until(
        () => phone.pc.saves.contains('Mind the crane.'),
        what: 'the other box to be saved',
      );

      expect(
        (pc: phone.pc.saves.join(' '), phone: phone.words),
        (
          pc: 'As today. By the east door. Mind the crane.',
          phone: 'As today, docked.',
        ),
      );
    },
  );

  group(
    'Given "As today." saved in the box of a chat on a phone, by a PC as new as its Ruddr that tells it nothing of that box, and "As today, docked." typed since, its save on its way to a PC that never has it,',
    () {
      late _Typed phone;

      setUp(() async {
        phone = await _Typed.into((_) => const ChatId(1), asNew: true);
      });

      test(
        'when its network goes and is back a moment later, '
        'then the PC gets "As today, docked." once, sooner than a save waits for its answer.',
        () async {
          await phone.losesItsNetwork();

          final (:saves, :soon) = await phone.saves();

          expect(saves, _eachOnce);
          expect(soon, isTrue);
        },
      );

      test(
        'when it moves to another network, '
        'then the PC gets "As today, docked." once, sooner than a save waits for its answer.',
        () async {
          phone.movesToAnother();

          final (:saves, :soon) = await phone.saves();

          expect(saves, _eachOnce);
          expect(soon, isTrue);
        },
      );
    },
  );
}
