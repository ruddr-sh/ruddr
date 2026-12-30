import 'dart:async';
import 'dart:convert' show latin1, utf8;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/as_told.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show decisionsProvider;
import 'package:ruddr_flutter/src/backend/phone_copy.dart' show Seal;
import 'package:ruddr_flutter/src/backend/server_backend.dart'
    show ServerBackend;
import 'package:ruddr_flutter/src/backend/token_keep.dart' show pairingNameOf;
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionId;
import 'package:ruddr_flutter/src/model/picture.dart' show InChat;
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/phone/bring_in_screen.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/phone_runtime.dart';
import 'package:ruddr_flutter/src/shell/calls.dart' show threadWithin;
import 'package:ruddr_flutter/src/shell/changes_state.dart'
    show installedBuildNumberProvider;
import 'package:ruddr_flutter/src/shell/chat_models.dart'
    show chatModelsProvider;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/kept_sends.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart' show MessageShot;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/out_of_reach.dart'
    show unreachedFigures;
import 'package:ruddr_flutter/src/shell/rail_choices.dart';
import 'package:ruddr_flutter/src/shell/send_to.dart';

import '../backend/bring_in_wire_test.dart' show designPagesOnTheWire;
import '../backend/calls_test.dart' show called, hearsShown;
import '../backend/decisions_test.dart'
    show changedTo, decisionsOf, p3Row, p8Row, p8Snapshot;
import '../backend/project_colours_test.dart'
    show projectsSnapshot, weatherAppView;
import '../backend/projects_test.dart' show larchView, pebbleSyncView;
import '../backend/server_backend_test.dart' show searchRow, snapshotOf;
import '../shell/attention_test.dart' show inThread;
import '../support/app.dart' show drawingClock;
import '../support/begun.dart' show Device, heldIn;
import '../support/calls.dart' show onToast;
import '../support/fake_api.dart';
import '../support/focus.dart' show chatRowOf, countsOn, rowReads;
import '../support/images.dart' show searchScreen;
import '../support/machine.dart' show onFoot;
import '../support/motion.dart';
import '../support/phone_copy.dart';
import '../support/late_ask.dart' show onCard;
import '../support/phone_decision.dart'
    show answerButton, onDecision, swipeRight, wordsOnDecision;
import '../support/sign_in.dart' show toastPlace;
import '../support/standing_sheets.dart' show toastWords;
import '../support/system.dart' show moveAppTo;
import '../support/wire_fixtures.dart' show pushRequest, retryFixRow, statusOf;
import 'opens_at_once_test.dart' show untilSo;

// Ruddr opens on your phone with your chats as you last saw them (A619;
// phone-open/p3 A): what your PC last told it stands at once, with a signal
// or none, and your PC says what of it still holds. Each through the phone's
// own launch, over a PC the test speaks for.

/// Search's row, as its PC lists it.
final _search = searchRow();

/// The lists with Search alone, and the machine at 58% of its CPU.
ListsAsTold get _lists => ListsAsTold(
  rows: {2: _search},
  projects: const {},
  agents: const [],
  decisions: const {},
  pages: const {},
  machine: wire.Machine(cpu: 58),
);

/// Contagens' Finished, and decision [id] of Brief's.
const _contagensFinished = CallItem(CallType.finished, ChatId(5));
CallItem _decision(int id) =>
    CallItem(CallType.decision, const ChatId(3), decision: DecisionId(id));

/// Your words [text] in a chat's box, as its PC has them.
wire.ChatDraft _draft(String text, {required int version}) => wire.ChatDraft(
  text: text,
  at: DateTime.utc(2026, 11, 6, 14, version),
  version: version,
);

/// The open chat's box.
final _box = find.descendant(
  of: find.byType(ChatScreen),
  matching: find.byType(EditableText),
);

/// Ruddr goes behind on [phone], where Android may end it: what it then has
/// of the lists.
Future<ListsAsTold> _behindThenKept(
  WidgetTester tester,
  KeptPhone phone,
) async {
  final before = _written(phone);
  for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await untilSo(
    tester,
    () => _written(phone) != before,
    what: 'the lists, kept',
  );
  for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  return (await tester.runAsync(
    () => phone.copyBy('build-1').read('token-1'),
  ))!.lists;
}

/// The file [name] on [phone], the lists' unless given, as it stands: sealed
/// anew, no two are the same.
String? _written(KeptPhone phone, [String name = 'lists']) {
  final file = File('${phone.folder.path}/$name');
  return file.existsSync() ? latin1.decode(file.readAsBytesSync()) : null;
}

/// Opens Ruddr on [phone] over [api], by a tap on the notification of
/// [startedBy] where given, and waits until it read every chat kept there:
/// only then does it ask its PC for them. With [build7], this Ruddr's build is
/// 7, by which it knows what a PC's own can do.
Future<PhoneRuntimes> _open(
  WidgetTester tester,
  KeptPhone phone,
  FakeApi api, {
  String build = 'build-1',
  bool build7 = false,
  CallItem? startedBy,
}) async {
  final runtimes = await openKept(
    tester,
    phone,
    api,
    build: build,
    kept: [
      if (build7) ...[
        ...Device().start,
        installedBuildNumberProvider.overrideWithValue(7),
      ],
    ],
    startedBy: startedBy,
  );
  await untilSo(
    tester,
    () => api.modelStreams.isNotEmpty,
    what: "the chats' stream",
  );
  await settle(tester);
  return runtimes;
}

/// Its PC tells [act] of [api], and the window takes it.
Future<void> _tells(WidgetTester tester, Future<void> Function() act) async {
  await tester.runAsync(act);
  await settle(tester);
}

/// Opens Search from Home's list.
Future<void> _openSearch(WidgetTester tester) async {
  await tester.tap(chatRowOf('Search'));
  await settle(tester);
}

/// Search's turn, which finished with "The second won.", as its PC calls it.
final _searchFinished = wire.CallView(
  id: 61,
  type: wire.CallType.finished,
  chatId: 2,
  at: DateTime.utc(2026, 11, 6, 15, 2),
  showAs: wire.CallShow.toast,
  chatName: 'Search',
  avatarSeed: 'aae2',
  title: 'The second won.',
);

/// [api]'s PC calls Search's finished turn, saying first that it hears which
/// calls Ruddr shows.
Future<void> _callsSearch(WidgetTester tester, FakeApi api) =>
    _tells(tester, () async {
      await api.tellCall(hearsShown);
      await api.tellCall(called(_searchFinished));
    });

/// [api]'s PC lists Search, then tells its messages, the last "The second
/// won.".
Future<void> _tellsSearch(WidgetTester tester, FakeApi api) =>
    _tells(tester, () async {
      await api.list(snapshotOf([_search]));
      await api.tellModels(
        modelSaying(2, ['Two layouts are ready.', 'The second won.']),
      );
    });

/// The toasts that show, and what [api]'s PC last heard of where you are: the
/// threads you read there, by their names, and the calls Ruddr showed you.
({int toasts, String reads, String shown}) _heardOf(FakeApi api) {
  final place = api.callWatches.last.places.last;
  return (
    toasts: onToast(find.text('Open')).evaluate().length,
    reads: place.reads!.join(','),
    shown: place.shown!.join(','),
  );
}

/// Each time Ruddr told [api]'s PC that you saw a chat.
List<List<Object?>> _seens(FakeApi api) => [
  for (final call in api.calls)
    if (call.first == 'seenChat') call,
];

/// The chats Ruddr reads from the phone, in order, from now until it read
/// [all].
Future<List<int>> _reads(WidgetTester tester, {required int all}) async {
  final read = <int>[];
  final models =
      ProviderScope.containerOf(
        tester.element(find.byType(Home, skipOffstage: false)),
      ).listen(chatModelsProvider, (_, models) {
        for (final chat in models.keys) {
          if (!read.contains(chat.value)) read.add(chat.value);
        }
      }, fireImmediately: true);
  await untilSo(tester, () => read.length == all, what: 'the chats kept');
  models.close();
  return read;
}

/// Turns the decision's screen to its option A, by its dot.
Future<void> _toOptionA(WidgetTester tester) async {
  final semantics = tester.ensureSemantics();
  await tester.pump();
  await tester.tap(find.bySemanticsLabel('Option A'));
  semantics.dispose();
  await settle(tester);
}

/// How much of Home's foot's figure [label] shows.
double _figureShown(WidgetTester tester, String label) {
  var shown = 1.0;
  tester.element(onFoot(find.text(label))).visitAncestorElements((each) {
    if (each.widget case Opacity(:final opacity)) shown *= opacity;
    return true;
  });
  return shown;
}

/// Brief's row, whose decision P8 is.
final _brief = searchRow().copyWith(chatId: 3, name: 'Brief');

/// P8's row once its agent settled it on B.
final _p8SettledOnB = p8Row(state: wire.DecisionState.settled).copyWith(
  chosen: [wire.TitledOption(id: 'B', title: 'Always its own window')],
);

/// P8's settle on B, as its thread has it.
final _settledOnB = wire.DecisionEntry(
  kind: wire.DecisionEntryKind.settle,
  at: DateTime.utc(2026, 11, 6, 17, 44),
  options: ['B'],
);

/// Retry fix's row, its agent blocked on [asks].
wire.ChatListRow _asking(List<wire.ApprovalRequest> asks) => retryFixRow(
  status: statusOf(wire.AgentState.blocked, blockKind: 'permission'),
  approvals: asks,
);

/// Lets time pass until every stream of [api]'s that the silence ended is open
/// again, each trying a while after the last.
Future<void> _openAgain(WidgetTester tester, FakeApi api) async {
  bool open() => [
    api.lists.last,
    api.modelStreams.last,
    api.decisionLists.last,
    ?api.decisionViews[8]?.last,
  ].every((stream) => !stream.isClosed);
  for (var tries = 0; !open(); tries++) {
    if (tries == 60) fail("The PC's streams never opened again.");
    await tester.pump(const Duration(seconds: 1));
  }
}

/// The phone reaches [api]'s PC again, which runs build [build] and does [act],
/// telling what it holds on the streams that open again: what waited for it
/// goes.
Future<void> _isBack(
  WidgetTester tester,
  FakeApi api,
  Future<void> Function() act, {
  required int build,
}) async {
  api
    ..isThere = true
    ..serverChanges = wire.ServerChanges(
      build: 'build-$build',
      buildNumber: build,
      changes: [],
    );
  await _openAgain(tester, api);
  await _tells(tester, act);
  await _tells(tester, () async {});
}

/// The answers to P8 that [api]'s PC got, in order.
List<String> _answers(FakeApi api) => [
  for (final call in api.calls)
    if (call case ['answer', 8, _, final List<String> options, ...])
      'P8: ${options.join(', ')}',
];

void main() {
  group(
    'Given a phone that kept Search, its last message "Two layouts are ready.", and its PC silent,',
    () {
      late KeptPhone phone;
      late FakeApi api;

      setUp(() async {
        phone = KeptPhone();
        api = FakeApi();
        await phone.left(
          lists: _lists,
          models: toldModels([
            modelSaying(2, ['Two layouts are ready.'], mark: 'twelve'),
          ]),
        );
      });

      testWidgets('when Ruddr opens, '
          'then Search stands in the list before any time passes.', (
        tester,
      ) async {
        await openKept(tester, phone, api);

        expect(chatRowOf('Search').hitTestable(), findsOneWidget);
      });

      testWidgets('when Ruddr opens and Search is tapped, '
          'then its last message stands in its thread.', (tester) async {
        await _open(tester, phone, api);

        await _openSearch(tester);

        expect(inThread('Two layouts are ready.'), findsOneWidget);
      });

      testWidgets('when Ruddr opens, '
          "then the foot's figures stand dim.", (tester) async {
        await openKept(tester, phone, api);

        expect(_figureShown(tester, '58%'), unreachedFigures);
      });

      testWidgets("when Ruddr opens and its PC's first reading comes, "
          "then the foot's figures stand whole.", (tester) async {
        await _open(tester, phone, api);

        await _tells(
          tester,
          () => api.tellMachine(
            wire.MachineEvent(
              kind: wire.MachineEventKind.reading,
              machine: wire.Machine(cpu: 21),
            ),
          ),
        );

        expect(_figureShown(tester, '21%'), 1);
      });

      testWidgets('when Ruddr opens, '
          'then it names Search to its PC by the mark it was kept with.', (
        tester,
      ) async {
        await _open(tester, phone, api);

        expect(api.modelsHolds, [
          {2: 'twelve'},
        ]);
      });

      testWidgets('when a Ruddr of another build opens, '
          'then it shows Search, and names no mark.', (tester) async {
        await _open(tester, phone, api, build: 'build-2');

        await _openSearch(tester);

        expect(inThread('Two layouts are ready.'), findsOneWidget);
        expect(api.modelsHolds, [<int, String>{}]);
      });

      testWidgets('when Ruddr opens and its PC lists Contagens alone, '
          'then Search leaves the list for it.', (tester) async {
        await _open(tester, phone, api);

        await _tells(
          tester,
          () => api.list(
            snapshotOf([searchRow().copyWith(chatId: 5, name: 'Contagens')]),
          ),
        );

        expect(
          (
            chatRowOf('Search').evaluate().length,
            chatRowOf('Contagens').evaluate().length,
          ),
          (0, 1),
        );
      });

      testWidgets(
        'when Ruddr opens, Search is opened, and its PC says that it answered since, '
        'then the new message stands after the one kept.',
        (tester) async {
          await _open(tester, phone, api);
          await _openSearch(tester);

          await _tells(tester, () async {
            await api.tellModels(
              wire.ChatModelEvent(
                kind: wire.ChatModelEventKind.listed,
                chatIds: [2],
              ),
            );
            await api.tellModels(
              modelSaying(2, ['Two layouts are ready.', 'The second won.']),
            );
          });

          expect(
            tester.getTopLeft(inThread('The second won.')).dy,
            greaterThan(
              tester.getBottomLeft(inThread('Two layouts are ready.')).dy,
            ),
          );
        },
      );

      testWidgets(
        'when Ruddr opens, Search is opened and left, and its PC answers, '
        'then the PC is never told that you saw Search.',
        (tester) async {
          await _open(tester, phone, api);
          await _openSearch(tester);
          await tester.binding.handlePopRoute();
          await settle(tester);

          await _tells(tester, () async {
            await api.list(snapshotOf([_search]));
            await api.tellModels(
              modelSaying(2, ['Two layouts are ready.', 'The second won.']),
            );
          });

          expect(api.calls.where((call) => call.first == 'seenChat'), isEmpty);
        },
      );

      testWidgets(
        'when Ruddr opens, Search is opened, and its PC answers while it shows, '
        'then the PC is told that you see it.',
        (tester) async {
          await _open(tester, phone, api);
          await _openSearch(tester);

          await _tells(tester, () async {
            await api.list(snapshotOf([_search]));
            await api.tellModels(
              modelSaying(2, ['Two layouts are ready.', 'The second won.']),
            );
          });

          expect(
            api.calls.where((call) => call.first == 'seenChat').firstOrNull,
            ['seenChat', 2, true],
          );
        },
      );

      testWidgets('when Ruddr opens, '
          'then it asks its PC for no changes.', (tester) async {
        await _open(tester, phone, api);

        expect(api.calls.where((call) => call.first == 'changes'), isEmpty);
      });

      testWidgets(
        'when Ruddr opens and its PC says that the phone is unpaired, '
        'then Pair with your PC takes the place of your chats, and none of them is on the phone.',
        (tester) async {
          await _open(tester, phone, api);

          await _tells(
            tester,
            () async => api.pairingWatches.last.states.add(
              wire.PairingState(stand: wire.PairingStand.open),
            ),
          );
          await untilSo(
            tester,
            () => phone.files.isEmpty,
            what: 'the chats let go of',
          );

          expect(find.byType(PairWithPcScreen), findsOneWidget);
          expect((phone.files.length, phone.keep.copy), (0, null));
        },
      );
    },
  );

  group(
    'Given a phone that kept Search, and Ruddr open there on Search as it was kept,',
    () {
      late KeptPhone phone;
      late FakeApi api;

      setUp(() async {
        phone = KeptPhone();
        api = FakeApi();
        await phone.left(
          lists: _lists,
          models: toldModels([
            modelSaying(2, ['Two layouts are ready.'], mark: 'twelve'),
          ]),
        );
      });

      Future<void> opensOnSearch(WidgetTester tester) async {
        await _open(tester, phone, api);
        await _openSearch(tester);
      }

      testWidgets(
        'when its PC calls its finished turn ahead of its messages, '
        'then no toast shows yet, and the PC hears that you read no chat and were shown nothing (A674).',
        (tester) async {
          await opensOnSearch(tester);

          await _callsSearch(tester, api);

          expect(_heardOf(api), (toasts: 0, reads: '', shown: ''));
        },
      );

      testWidgets(
        'when its PC calls its finished turn, then tells its messages, '
        'then no toast shows, and the PC hears that you read it there (A674).',
        (tester) async {
          await opensOnSearch(tester);

          await _callsSearch(tester, api);
          await _tellsSearch(tester, api);

          expect(_heardOf(api), (toasts: 0, reads: 'chat:2', shown: '61'));
        },
      );

      testWidgets(
        'when its PC tells its messages, then calls its finished turn, '
        'then no toast shows, and the PC hears that you read it there (A674).',
        (tester) async {
          await opensOnSearch(tester);

          await _tellsSearch(tester, api);
          await _callsSearch(tester, api);

          expect(_heardOf(api), (toasts: 0, reads: 'chat:2', shown: '61'));
        },
      );

      testWidgets(
        'when its PC calls its finished turn, and Back leaves it before its messages come, '
        'then its toast shows over Home, and the PC hears that it did (A674).',
        (tester) async {
          await opensOnSearch(tester);

          await _callsSearch(tester, api);
          await tester.binding.handlePopRoute();
          await settle(tester);

          expect(_heardOf(api), (toasts: 1, reads: '', shown: '61'));
        },
      );

      testWidgets(
        'when its PC tells its messages, Back leaves it, and its PC calls its finished turn, '
        'then its toast shows over Home, and the PC hears that you read no chat (A674).',
        (tester) async {
          await opensOnSearch(tester);
          await _tellsSearch(tester, api);
          await tester.binding.handlePopRoute();
          await settle(tester);

          await _callsSearch(tester, api);

          expect(_heardOf(api), (toasts: 1, reads: '', shown: '61'));
        },
      );

      testWidgets(
        'when its PC calls its finished turn, and never tells its messages, '
        'then its toast shows (A674).',
        (tester) async {
          await opensOnSearch(tester);

          await _callsSearch(tester, api);
          await tester.pump(threadWithin);
          await settle(tester);

          expect(_heardOf(api), (toasts: 1, reads: '', shown: '61'));
        },
      );

      testWidgets(
        'when its PC calls its finished turn, and Ruddr goes behind before its messages come, '
        'then the PC hears of none shown, and so sends it to your phone (A674).',
        (tester) async {
          await opensOnSearch(tester);

          await _callsSearch(tester, api);
          addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
          await moveAppTo(tester, AppLifecycleState.paused);
          await settle(tester);

          final place = api.callWatches.last.places.last;
          expect(
            (front: place.front, shown: place.shown!.join(',')),
            (front: false, shown: ''),
          );
        },
      );
    },
  );

  group(
    'Given a phone that kept Search, its file cut short, and Contagens whole,',
    () {
      late KeptPhone phone;
      late FakeApi api;

      setUp(() async {
        phone = KeptPhone();
        api = FakeApi();
        await phone.left(
          lists: _lists.copyWith(
            rows: {
              2: _search,
              5: searchRow().copyWith(chatId: 5, name: 'Contagens'),
            },
          ),
          models: toldModels([
            modelSaying(2, ['Two layouts are ready.'], mark: 'twelve'),
            modelSaying(5, ['Counted.'], mark: 'five'),
          ]),
        );
        final file = File('${phone.folder.path}/chat-2');
        final bytes = file.readAsBytesSync();
        file.writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 2));
      });

      testWidgets('when Ruddr opens, '
          'then both stand in the list, and it names Contagens alone.', (
        tester,
      ) async {
        await _open(tester, phone, api);

        expect(
          (
            chatRowOf('Search').evaluate().length,
            chatRowOf('Contagens').evaluate().length,
            '${api.modelsHolds.single}',
          ),
          (1, 1, '{5: five}'),
        );
      });

      testWidgets('when Ruddr opens, '
          "then Search's file is on the phone no more, and Contagens' is.", (
        tester,
      ) async {
        await _open(tester, phone, api);
        await untilSo(
          tester,
          () => !phone.files.contains('chat-2'),
          what: "Search's file let go of",
        );

        expect(phone.files, {'lists', 'past', 'chat-5'});
      });

      group(
        'when Ruddr opens, Search is opened, and its PC tells of an answer there at 15:30 ahead of its messages,',
        () {
          final answered = DateTime.utc(2026, 11, 6, 15, 30);

          Future<void> tellsOfAnswer(WidgetTester tester) async {
            api.modelsInLine.add(2);
            await _open(tester, phone, api);
            await _openSearch(tester);
            await _tells(
              tester,
              () => api.list(
                snapshotOf([
                  searchRow().copyWith(chatId: 5, name: 'Contagens'),
                  _search.copyWith(forYouAt: answered),
                ]),
              ),
            );
          }

          testWidgets('then its PC hears nothing of what you saw.', (
            tester,
          ) async {
            await tellsOfAnswer(tester);

            expect(_seens(api), isEmpty);
          });

          testWidgets('and then its messages, '
              'then its PC hears that you saw it, the answer too.', (
            tester,
          ) async {
            await tellsOfAnswer(tester);

            await _tells(
              tester,
              () => api.tellModels(modelSaying(2, ['The second won.'])),
            );

            expect(_seens(api), [
              ['seenChat', 2, true, answered],
            ]);
          });
        },
      );
    },
  );

  group('Given a phone that kept twenty chats, and its PC silent,', () {
    late KeptPhone phone;

    setUp(() async {
      phone = KeptPhone();
      await phone.left(
        lists: _lists.copyWith(
          rows: {
            for (var chat = 1; chat <= 20; chat++)
              chat: searchRow().copyWith(
                chatId: chat,
                name: 'Chat $chat',
                // The last one kept stands at the top of Home's list.
                latestMessageAt: DateTime.utc(2026, 11, 6, 12, chat),
              ),
          },
        ),
        models: toldModels([
          for (var chat = 1; chat <= 20; chat++)
            modelSaying(chat, ['Said in $chat.']),
        ]),
      );
    });

    testWidgets(
      'when Ruddr opens, and chat 20 is tapped as the first ones are read, '
      'then it is read ahead of chat 19.',
      (tester) async {
        await openKept(tester, phone, FakeApi());

        await tester.tap(chatRowOf('Chat 20'));
        await settle(tester);
        final read = await _reads(tester, all: 20);

        expect(read.indexOf(20), lessThan(read.indexOf(19)));
      },
    );

    testWidgets("when chat 20's Finished opens Ruddr, "
        'then it is read ahead of chat 19.', (tester) async {
      await openKept(
        tester,
        phone,
        FakeApi(),
        startedBy: const CallItem(CallType.finished, ChatId(20)),
      );

      final read = await _reads(tester, all: 20);

      expect(read.indexOf(20), lessThan(read.indexOf(19)));
    });
  });

  testWidgets('Given a phone whose kept lists were cut short, '
      'when Ruddr opens, '
      'then none of what it kept stays there but the key its pictures have.', (
    tester,
  ) async {
    final phone = KeptPhone();
    await tester.runAsync(() => phone.left(lists: _lists));
    final key = phone.keep.copy;
    final file = File('${phone.folder.path}/lists');
    file.writeAsBytesSync(file.readAsBytesSync().sublist(0, 40));

    await openKept(tester, phone, FakeApi());
    await untilSo(tester, () => phone.files.isEmpty, what: 'the files gone');

    expect((phone.files.length, phone.keep.copy), (0, key));
  });

  testWidgets(
    'Given a phone whose kept lists were cut short, and its PC silent, '
    'when Ruddr opens and a second passes, '
    "then Ruddr's face stands in the list's place, reading your chats.",
    (tester) async {
      final phone = KeptPhone();
      await tester.runAsync(() => phone.left(lists: _lists));
      final file = File('${phone.folder.path}/lists');
      file.writeAsBytesSync(file.readAsBytesSync().sublist(0, 40));

      await openKept(tester, phone, FakeApi());
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Reading your chats…'), findsOneWidget);
    },
  );

  testWidgets(
    'Given a phone that kept a list with no chats, and its PC silent, '
    'when Ruddr opens and a second passes, '
    "then Ruddr's face stands there, reading your chats, and nothing says that there are none.",
    (tester) async {
      final phone = KeptPhone();
      await tester.runAsync(
        () => phone.left(lists: _lists.copyWith(rows: const {})),
      );

      await openKept(tester, phone, FakeApi());
      await tester.pump(const Duration(seconds: 1));

      expect(
        (
          find.text('Reading your chats…').evaluate().length,
          find.textContaining('No chats yet').evaluate().length,
          find.textContaining('Bring in').evaluate().length,
        ),
        (1, 0, 0),
      );
    },
  );

  group(
    "Given a phone that kept a list with no chats, and its PC running kestrel's Design pages in a terminal,",
    () {
      late KeptPhone phone;
      late FakeApi api;

      setUp(() async {
        phone = KeptPhone();
        api = FakeApi()
          ..foundRepositories = [
            wire.FoundRepository(
              name: 'kestrel',
              folder: '~/code/kestrel',
              agents: [designPagesOnTheWire()],
            ),
          ];
        await phone.left(lists: _lists.copyWith(rows: const {}));
      });

      testWidgets('when Ruddr opens and its PC has told no list yet, '
          "then Bring in doesn't open.", (tester) async {
        await _open(tester, phone, api);

        expect(find.byType(BringInScreen), findsNothing);
      });

      testWidgets('when Ruddr opens and its PC lists no chat, '
          'then Bring in opens by itself.', (tester) async {
        await _open(tester, phone, api);

        await _tells(tester, () => api.list(snapshotOf([])));

        expect(find.byType(BringInScreen), findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given a phone that kept Larch's Search and Contagens, Larch hidden on it since, and its PC silent, "
    'when Ruddr opens, '
    'then Contagens stands in the list, and Search nowhere.',
    (tester) async {
      final phone = KeptPhone();
      await tester.runAsync(
        () => phone.left(
          lists: _lists.copyWith(
            projects: {1: larchView()},
            rows: {
              2: _search.copyWith(projectId: 1),
              5: searchRow().copyWith(chatId: 5, name: 'Contagens'),
            },
          ),
        ),
      );

      await openKept(
        tester,
        phone,
        FakeApi(),
        kept: [
          railChoicesAtStartProvider.overrideWithValue(
            const RailChoices(hidden: {ProjectId(1)}),
          ),
        ],
      );

      expect(
        (
          chatRowOf('Contagens').evaluate().length,
          chatRowOf('Search').evaluate().length,
        ),
        (1, 0),
      );
    },
  );

  testWidgets(
    'Given a phone that kept pebble_sync and weather_app, Ruddr open on it, '
    'when its PC says that weather_app was deleted, and Ruddr goes behind, '
    'then the phone keeps pebble_sync alone.',
    (tester) async {
      final phone = KeptPhone();
      final (kept, deleted) = (pebbleSyncView(), weatherAppView());
      await tester.runAsync(
        () => phone.left(
          lists: _lists.copyWith(
            projects: {kept.id: kept, deleted.id: deleted},
          ),
        ),
      );
      final api = FakeApi()..projectViews = [kept, deleted];
      await _open(tester, phone, api);

      await _tells(
        tester,
        () => api.tellProjects(projectsSnapshot([pebbleSyncView()])),
      );
      final lists = await _behindThenKept(tester, phone);

      expect(lists.projects!.keys, [kept.id]);
    },
  );

  testWidgets(
    'Given a phone that kept Search by a pairing that ended, paired anew since, and its PC silent, '
    'when Ruddr opens, '
    'then Search stands nowhere, and nothing of it is on the phone.',
    (tester) async {
      final phone = KeptPhone();
      await tester.runAsync(
        () => phone.left(
          lists: _lists,
          models: toldModels([
            modelSaying(2, ['Two layouts are ready.']),
          ]),
          token: 'token-0',
        ),
      );

      await openKept(tester, phone, FakeApi());
      await untilSo(
        tester,
        () => phone.files.isEmpty,
        what: 'the chats let go of',
      );

      expect(chatRowOf('Search'), findsNothing);
      expect(phone.files, isEmpty);
    },
  );

  testWidgets('Given a phone that kept Search and Contagens, '
      'when Ruddr opens, Search alone answers, and Ruddr goes behind, '
      "then Search's file is written anew, and Contagens' stays as it was.", (
    tester,
  ) async {
    final phone = KeptPhone();
    final contagens = searchRow().copyWith(chatId: 5, name: 'Contagens');
    await tester.runAsync(
      () => phone.left(
        lists: _lists.copyWith(rows: {2: _search, 5: contagens}),
        models: toldModels([
          modelSaying(2, ['Two layouts are ready.'], mark: 'twelve'),
          modelSaying(5, ['Counted.'], mark: 'five'),
        ]),
      ),
    );
    final before = (_written(phone, 'chat-2'), _written(phone, 'chat-5'));
    final api = FakeApi();
    await _open(tester, phone, api);
    await _tells(tester, () async {
      await api.tellModels(
        wire.ChatModelEvent(
          kind: wire.ChatModelEventKind.listed,
          chatIds: [2, 5],
        ),
      );
      await api.tellModels(
        modelSaying(2, ['Two layouts are ready.', 'The second won.']),
      );
    });

    await _behindThenKept(tester, phone);

    expect(_written(phone, 'chat-2') == before.$1, isFalse);
    expect(_written(phone, 'chat-5') == before.$2, isTrue);
  });

  testWidgets(
    "Given a phone that kept a reading of its PC with hc's core not answering and its disk full, and its PC silent, "
    'when Ruddr opens, '
    'then the foot says neither.',
    (tester) async {
      final phone = KeptPhone();
      await tester.runAsync(
        () => phone.left(
          lists: _lists.copyWith(
            machine: wire.Machine(
              cpu: 58,
              coreAnswers: false,
              diskTrouble: wire.DiskTrouble(
                kind: wire.DiskTroubleKind.full,
                since: DateTime.utc(2026, 11, 6, 12),
              ),
            ),
          ),
        ),
      );

      await openKept(tester, phone, FakeApi());

      expect(onFoot(find.text('58%')), findsOneWidget);
      expect(
        [
          for (final words in [
            "Your agents can't run now",
            "Your PC's disk is full",
          ])
            find.textContaining(words).evaluate().length,
        ],
        [0, 0],
      );
    },
  );

  testWidgets(
    "Given a phone that kept Search, not seen since its agent's last answer, and P8 waiting on you, and its PC silent, "
    'when Ruddr opens and a second passes, '
    'then the phone shows no notification, and Ruddr no toast.',
    (tester) async {
      final phone = KeptPhone();
      await tester.runAsync(
        () => phone.left(
          lists: _lists.copyWith(decisions: {8: p8Row()}),
          models: toldModels([
            modelSaying(2, ['Two layouts are ready.']),
          ]),
        ),
      );

      await _open(tester, phone, FakeApi());
      await tester.pump(const Duration(seconds: 1));

      expect(
        (
          phone.notifications.shown.length,
          find
              .descendant(of: toastPlace, matching: find.byType(Text))
              .evaluate()
              .length,
        ),
        (0, 0),
      );
    },
  );

  testWidgets(
    'Given a phone that kept Search, with your photo of the belt in it, which it drew, and its PC silent, '
    'when Ruddr opens and Search is opened, '
    "then the photo stands in your message, with nothing asked of its PC.",
    (tester) async {
      const id = '20261106T150000.000Z-belt.png';
      final belt = searchScreen(width: 480, height: 360);
      final phone = KeptPhone();
      await tester.runAsync(() async {
        await phone.left(
          lists: _lists,
          models: toldModels([
            modelOf(2, [
              yourItem('2:0', 'The belt.', images: [id], minute: 0),
            ]),
          ]),
        );
        await ServerBackend(
          FakeApi()..chatImages[(2, id)] = ByteData.sublistView(belt),
          pictures: phone.pictures,
        ).readPicture(id, const InChat(ChatId(2)));
        await phone.pictures.written;
      });
      final api = FakeApi();
      await _open(tester, phone, api);

      await _openSearch(tester);
      MessageShot shot() => tester.widget(find.byType(MessageShot));
      await untilSo(tester, () => shot().picture != null, what: 'the photo');

      expect(shot().picture!.bytes, belt);
      expect(api.calls.where((call) => call.first == 'chatImage'), isEmpty);
    },
  );

  group(
    "Given a phone that kept Search alone, tapped on Contagens' Finished, which came since, and its PC silent,",
    () {
      late KeptPhone phone;
      late FakeApi api;

      setUp(() async {
        phone = KeptPhone();
        api = FakeApi();
        await phone.left(lists: _lists);
      });

      testWidgets('when Ruddr opens and a second passes, '
          "then Ruddr's face stands, and no Home before it.", (tester) async {
        await openKept(tester, phone, api, startedBy: _contagensFinished);
        final first = find.byType(Home).hitTestable().evaluate().length;

        await tester.pump(const Duration(seconds: 1));

        expect(
          (
            first,
            find.byType(Home).hitTestable().evaluate().length,
            find.byType(OnItsWayFace).evaluate().length,
          ),
          (0, 0, 1),
        );
      });

      testWidgets('when Ruddr opens and its PC lists Contagens, '
          'then its chat stands.', (tester) async {
        await openKept(tester, phone, api, startedBy: _contagensFinished);

        await _tells(
          tester,
          () => api.list(
            snapshotOf([
              searchRow().copyWith(chatId: 5, name: 'Contagens'),
              _search,
            ]),
          ),
        );

        expect(
          tester.widget<ChatScreen>(find.byType(ChatScreen)).chat,
          const ChatId(5),
        );
      });
    },
  );

  testWidgets(
    'Given "And the empty state." Not sent in Contagens, which the phone keeps no chat of yet, '
    'when Ruddr opens and its PC lists it, '
    'then the phone still keeps the message.',
    (tester) async {
      final phone = KeptPhone();
      await tester.runAsync(() => phone.left(lists: _lists));
      final device = Device();
      device.file.keep(
        KeptSends(pairingNameOf('token-1'), [
          KeptSend(
            sendId: 'w1-4',
            at: drawingClock().now(),
            words: 'And the empty state.',
            to: const ToChat(ChatId(5), shown: 'And the empty state.'),
            notSent: true,
          ),
        ]),
      );
      final api = FakeApi()
        ..serverChanges = wire.ServerChanges(
          build: 'server-1',
          buildNumber: 1,
          changes: [],
        );
      await openKept(tester, phone, api, kept: device.start);

      await _tells(tester, () async {
        api.pairingWatches.last.states.add(
          wire.PairingState(stand: wire.PairingStand.paired),
        );
        await pumpEventQueue();
        await api.list(
          snapshotOf([
            _search,
            searchRow().copyWith(chatId: 5, name: 'Contagens'),
          ]),
        );
      });

      expect(device.file.holds, contains('And the empty state.'));
    },
  );

  group(
    'Given a phone that kept P8 waiting on you, opened on it, and P3, never opened, its PC silent,',
    () {
      late KeptPhone phone;

      setUp(() async {
        phone = KeptPhone();
        await phone.left(
          lists: _lists.copyWith(
            decisions: {8: p8Row(), 3: p3Row()},
            opened: {
              8: [p8Snapshot()],
            },
          ),
        );
      });

      testWidgets(
        "when P8's notification opens Ruddr and its option A is turned to, "
        'then its words read whole.',
        (tester) async {
          await openKept(tester, phone, FakeApi(), startedBy: _decision(8));
          await settle(tester);
          await _toOptionA(tester);

          expect(
            wordsOnDecision('In the side panel, scaled to fit.'),
            findsOneWidget,
          );
        },
      );

      testWidgets("when P3's notification opens Ruddr and a second passes, "
          "then Ruddr's face stands where its words will.", (tester) async {
        await openKept(tester, phone, FakeApi(), startedBy: _decision(3));

        await tester.pump(const Duration(seconds: 1));

        expect(find.byType(OnItsWayFace), findsOneWidget);
      });

      testWidgets(
        'when Ruddr opens, its PC says that P8 is settled, and Ruddr goes behind, '
        "then the phone keeps none of P8's words.",
        (tester) async {
          final api = FakeApi();
          await _open(tester, phone, api);
          await _tells(
            tester,
            () async => api.decisionLists.last.add(
              decisionsOf([p8Row(state: wire.DecisionState.settled), p3Row()]),
            ),
          );

          final kept = await _behindThenKept(tester, phone);

          expect(kept.opened, isEmpty);
        },
      );
    },
  );

  group(
    "Given a phone that kept P8 waiting on you, opened on it, its agent's reply unseen, and its PC silent,",
    () {
      late KeptPhone phone;
      late FakeApi api;

      setUp(() async {
        phone = KeptPhone();
        api = FakeApi();
        await phone.left(
          lists: _lists.copyWith(
            decisions: {8: p8Row().copyWith(replyUnseen: true)},
            opened: {
              8: [p8Snapshot()],
            },
          ),
        );
      });

      testWidgets("when P8's notification opens Ruddr, "
          'then the PC is never told that you saw the reply.', (tester) async {
        await _open(tester, phone, api, startedBy: _decision(8));

        expect(api.calls.where((call) => call.first == 'seen'), isEmpty);
      });

      testWidgets(
        "when P8's notification opens Ruddr, and its PC tells P8 with its reply, "
        'then the PC is told that you saw it.',
        (tester) async {
          await _open(tester, phone, api, startedBy: _decision(8));

          await _tells(tester, () async {
            api.decisionLists.last.add(
              decisionsOf([p8Row().copyWith(replyUnseen: true)]),
            );
            api.decisionViews[8]!.last.add(p8Snapshot());
          });

          expect(api.calls.where((call) => call.first == 'seen').firstOrNull, [
            'seen',
            8,
            1,
            1,
          ]);
        },
      );
    },
  );

  testWidgets(
    'Given a phone that kept P8 waiting on you and P3 settled, and its PC silent, '
    'when Ruddr opens, '
    'then it holds both decisions.',
    (tester) async {
      final phone = KeptPhone();
      await tester.runAsync(
        () => phone.left(
          lists: _lists.copyWith(
            decisions: {
              3: p3Row(state: wire.DecisionState.settled),
              8: p8Row(),
            },
          ),
        ),
      );
      await openKept(tester, phone, FakeApi());
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Home)),
      );
      List<int> held() => [
        for (final each in container.read(decisionsProvider).value!)
          each.id.value,
      ];

      await untilSo(tester, () => held().length == 2, what: 'both decisions');

      expect(held(), [3, 8]);
    },
  );

  group(
    'Given a phone that kept nothing yet, and Ruddr open on it, its PC having told it Search, P8 opened on it and its machine,',
    () {
      late KeptPhone phone;

      setUp(() => phone = KeptPhone());

      /// Has [api]'s PC tell them, Ruddr open on P8.
      Future<void> hears(WidgetTester tester, FakeApi api) async {
        await _open(tester, phone, api, startedBy: _decision(8));
        await _tells(tester, () async {
          api.pages[(2, null)] = wire.ChatPage(
            items: [saidItem('2:0', 'Two layouts are ready.', minute: 0)],
          );
          api.decisionLists.last.add(decisionsOf([p8Row()]));
          api.decisionViews[8]!.last.add(p8Snapshot());
          await api.list(snapshotOf([_search]));
          await api.tellMachine(
            wire.MachineEvent(
              kind: wire.MachineEventKind.reading,
              machine: wire.Machine(cpu: 58),
            ),
          );
        });
      }

      testWidgets(
        'when Android ends it, and Ruddr opens again with its PC silent, '
        'then Search stands with its last message, over the figures from before.',
        (tester) async {
          await hears(tester, FakeApi());
          await _behindThenKept(tester, phone);
          await tester.pumpWidget(const SizedBox());

          await _open(tester, phone, FakeApi());
          final figure = _figureShown(tester, '58%');
          await _openSearch(tester);

          expect(
            (inThread('Two layouts are ready.').evaluate().length, figure),
            (1, unreachedFigures),
          );
        },
      );

      testWidgets(
        'when Android ends it, P8 is tapped again with its PC silent, and its option A is turned to, '
        'then its words read whole.',
        (tester) async {
          await hears(tester, FakeApi());
          await _behindThenKept(tester, phone);
          await tester.pumpWidget(const SizedBox());

          await openKept(tester, phone, FakeApi(), startedBy: _decision(8));
          await settle(tester);
          await _toOptionA(tester);

          expect(
            wordsOnDecision('In the side panel, scaled to fit.'),
            findsOneWidget,
          );
        },
      );

      testWidgets('when Ruddr goes behind, '
          "then Search's words are sealed on the phone.", (tester) async {
        final api = FakeApi();
        await hears(tester, api);
        await _tells(
          tester,
          () => api.tellModels(modelSaying(2, ['Two layouts are ready.'])),
        );

        await _behindThenKept(tester, phone);
        final saved = await tester.runAsync(() async {
          final seal = Seal(await phone.keep.copyKey());
          final files = <String, ({bool hasWords, String? opened})>{};
          for (final file in phone.folder.listSync().whereType<File>()) {
            final name = file.uri.pathSegments.last;
            final bytes = await file.readAsBytes();
            final packed = await seal.opens(bytes, name: name);
            files[name] = (
              hasWords: latin1.decode(bytes).contains('layouts'),
              opened: packed == null ? null : utf8.decode(gzip.decode(packed)),
            );
          }
          return files;
        });

        expect(
          saved!.values.map((file) => file.hasWords),
          everyElement(isFalse),
        );
        expect(
          saved.values.map((file) => file.opened),
          everyElement(isNotNull),
        );
        expect(saved['chat-2']?.opened, contains('Two layouts are ready.'));
      });
    },
  );

  group(
    'Given a phone that kept Search with "And the empty" in its box, and its PC silent,',
    () {
      late KeptPhone phone;
      late FakeApi api;

      setUp(() async {
        phone = KeptPhone();
        api = FakeApi();
        await phone.left(
          lists: _lists,
          models: toldModels([
            modelSaying(2, [
              'Two layouts are ready.',
            ], draft: _draft('And the empty', version: 4)),
          ]),
        );
      });

      testWidgets('when Ruddr opens and Search is opened, '
          'then its box holds it.', (tester) async {
        await _open(tester, phone, api);

        await _openSearch(tester);

        expect(heldIn(tester, _box), 'And the empty');
      });

      testWidgets(
        'when Ruddr opens on Search, and its PC says that you sent it from there since, '
        'then its box is empty.',
        (tester) async {
          await _open(tester, phone, api);
          await _openSearch(tester);

          await _tells(
            tester,
            () => api.tellModels(
              modelSaying(2, [
                'Two layouts are ready.',
              ], draft: _draft('', version: 6)),
            ),
          );

          expect(heldIn(tester, _box), '');
        },
      );
    },
  );

  group(
    'Given a phone that kept P8 waiting on you, opened on it, and its PC out of reach,',
    () {
      late KeptPhone phone;
      late FakeApi api;

      setUp(() async {
        phone = KeptPhone();
        api = FakeApi()..isThere = false;
        await phone.left(
          lists: _lists.copyWith(
            rows: {3: _brief},
            decisions: {8: p8Row()},
            opened: {
              8: [p8Snapshot()],
            },
          ),
        );
      });

      /// Opens P8 in Ruddr of build 7, and answers it with its option A.
      Future<void> answersA(WidgetTester tester) async {
        await _open(tester, phone, api, build7: true, startedBy: _decision(8));
        await _toOptionA(tester);
        await tester.tap(answerButton);
        await settle(tester);
      }

      /// The phone reaches its PC again, of build [build], which tells P8 as
      /// [row] and [view] have it.
      Future<void> isBack(
        WidgetTester tester, {
        required int build,
        required wire.Decision row,
        required wire.DecisionViewEvent view,
      }) => _isBack(tester, api, build: build, () async {
        await api.list(snapshotOf([_brief]));
        api.decisionLists.last.add(decisionsOf([row]));
        api.decisionViews[8]!.last.add(view);
      });

      testWidgets('when P8 is answered with A, and ten seconds pass, '
          'then it says that it was answered and is on its way, and no more.', (
        tester,
      ) async {
        await answersA(tester);

        await tester.pump(const Duration(seconds: 10));
        await settle(tester);

        expect(
          onDecision(find.textContaining('answered, on its way')),
          findsOneWidget,
        );
        expect(_answers(api), isEmpty);
      });

      testWidgets(
        'when P8 is answered with A, and its PC is back a minute later, P8 still open there, '
        'then the PC gets A once.',
        (tester) async {
          await answersA(tester);
          await tester.pump(const Duration(minutes: 1));

          await isBack(tester, build: 7, row: p8Row(), view: p8Snapshot());

          expect(_answers(api), ['P8: A']);
        },
      );

      testWidgets(
        "when P8 is answered with A, its PC is back, and Ruddr's first two asks for what it runs are lost, "
        'then the PC gets A once.',
        (tester) async {
          await answersA(tester);
          api.losesChanges = 2;

          await isBack(tester, build: 7, row: p8Row(), view: p8Snapshot());
          await tester.pump(const Duration(seconds: 5));
          await settle(tester);

          expect(_answers(api), ['P8: A']);
        },
      );

      testWidgets(
        'when P8 is answered with A, and its PC is back and says that P8 waits on its agent, '
        'then P8 needs you no more in its chat.',
        (tester) async {
          await answersA(tester);
          await isBack(tester, build: 7, row: p8Row(), view: p8Snapshot());

          await _tells(
            tester,
            () async => api.decisionLists.last.add(
              changedTo(
                p8Row().copyWith(
                  waitsOn: wire.DecisionWaitsOn.agent,
                  answered: [
                    wire.TitledOption(id: 'A', title: 'Docked, with Pop out'),
                  ],
                ),
              ),
            ),
          );
          await tester.binding.handlePopRoute();
          await settle(tester);

          expect(
            (
              rows: chatRowOf('Brief').evaluate().length,
              needs: countsOn(tester, 'Brief'),
            ),
            (rows: 1, needs: ''),
          );
        },
      );

      testWidgets(
        'when P8 is answered with A, and its PC is back, P8 settled on B there since, '
        'then it says that P8 is settled, and on B.',
        (tester) async {
          await answersA(tester);
          api.decisionRefusal = wire.AgentException(
            kind: wire.AgentErrorKind.invalid,
            message:
                'shell/p8 is settled: it takes only notes, replies and links',
          );

          await isBack(
            tester,
            build: 7,
            row: _p8SettledOnB,
            view: p8Snapshot().copyWith(thread: [_settledOnB]),
          );
          await swipeRight(tester);

          expect(
            onDecision(
              find.text(
                'Not sent · shell/p8 is settled: it takes only notes, replies '
                'and links.',
              ),
            ),
            findsOneWidget,
          );
          expect(onDecision(find.text('Settled on B')), findsOneWidget);
        },
      );

      testWidgets(
        'when P8 is answered with A, and its PC is back on an older build, which may take one answer twice, '
        "then A doesn't go to it again by itself.",
        (tester) async {
          await answersA(tester);

          await isBack(tester, build: 6, row: p8Row(), view: p8Snapshot());
          final lost = tester.takeException();

          expect(lost, isA<SocketException>());
          expect(_answers(api), isEmpty);
        },
      );
    },
  );

  testWidgets('Given a phone that kept Search, and its PC out of reach, '
      'when "And the empty state." is sent there, and its PC is back, '
      'then the PC gets it once.', (tester) async {
    final phone = KeptPhone();
    await tester.runAsync(
      () => phone.left(
        lists: _lists,
        models: toldModels([
          modelSaying(2, ['Two layouts are ready.']),
        ]),
      ),
    );
    final api = FakeApi()..isThere = false;
    await _open(tester, phone, api, build7: true);
    await _openSearch(tester);

    await tester.enterText(_box, 'And the empty state.');
    await tester.pump();
    await tester.tap(find.byType(SendButton));
    await settle(tester);
    await _isBack(tester, api, build: 7, () async {
      await api.list(snapshotOf([_search]));
      await api.tellModels(modelSaying(2, ['Two layouts are ready.']));
    });

    expect(
      [
        for (final call in api.calls)
          if (call.first == 'sendToChat') call[2],
      ],
      ['And the empty state.'],
    );
  });

  group(
    "Given a phone that kept Retry fix's Allow? of its push, and its PC out of reach for a minute,",
    () {
      late KeptPhone phone;
      late FakeApi api;

      setUp(() async {
        phone = KeptPhone();
        api = FakeApi()..isThere = false;
        await phone.left(
          lists: _lists.copyWith(
            rows: {
              1: _asking([pushRequest()]),
            },
            projects: {5: pebbleSyncView()},
            agents: api.agentDescriptors,
          ),
          models: toldModels([
            modelSaying(1, ['The push needs your OK.']),
          ]),
        );
      });

      /// Opens Retry fix in Ruddr of build 7, its PC unheard for a minute, and
      /// allows its push.
      Future<void> allows(WidgetTester tester) async {
        await _open(tester, phone, api, build7: true);
        await tester.pump(const Duration(minutes: 1));
        await tester.tap(chatRowOf('Retry fix'));
        await settle(tester);
        await tester.tap(onCard('Allow'));
        await settle(tester);
      }

      /// The phone reaches its PC again, Retry fix's agent blocked on [asks],
      /// or at work with none.
      Future<void> isBack(
        WidgetTester tester, {
        required List<wire.ApprovalRequest> asks,
      }) => _isBack(
        tester,
        api,
        build: 7,
        () => api.list(
          snapshotOf([
            asks.isEmpty
                ? retryFixRow(status: statusOf(wire.AgentState.working))
                : _asking(asks),
          ]),
        ),
      );

      testWidgets(
        'when the push is allowed, and ten seconds pass, '
        "then Retry fix's row says that it's on its way, and its thread doesn't say Allowed.",
        (tester) async {
          await allows(tester);

          await tester.pump(const Duration(seconds: 10));
          final allowed = onCard('Allowed').evaluate().length;
          await tester.binding.handlePopRoute();
          await settle(tester);
          final row = rowReads(tester, 'Retry fix').time;
          // None of its streams waits to open again as it closes.
          await _openAgain(tester, api);

          expect((row: row, allowed: allowed), (row: 'On its way', allowed: 0));
        },
      );

      testWidgets(
        'when the push is allowed, and its PC is back, asks for the push still, and takes the Allow, '
        "then its agent gets it once, the Allow? doesn't come back, and nothing more is said.",
        (tester) async {
          final taken = api.holdsAnswers = Completer();
          await allows(tester);

          await isBack(tester, asks: [pushRequest()]);
          taken.complete();
          await settle(tester);

          expect(api.allows, [('push', true)]);
          expect(onCard('Allow'), findsNothing);
          expect(toastWords(tester), isEmpty);
        },
      );

      testWidgets(
        "when the push is allowed, and its PC is back, telling its decisions, then its chats once hc told it its agents five seconds later, the push still asked, "
        "then the agent gets the Allow once, the Allow? doesn't come back, and nothing more is said.",
        (tester) async {
          api.answerRefusal = wire.AgentException(
            kind: wire.AgentErrorKind.unavailable,
            message: "hc hasn't told this server its terminals yet",
          );
          await allows(tester);

          await _isBack(
            tester,
            api,
            build: 7,
            () async => api.decisionLists.last.add(decisionsOf([])),
          );
          await tester.pump(const Duration(seconds: 5));
          final refused = api.calls.any((call) => call.first == 'answer');
          api.answerRefusal = null;
          await _tells(
            tester,
            () => api.list(
              snapshotOf([
                _asking([pushRequest()]),
              ]),
            ),
          );

          expect(
            (refused: refused, got: api.allows.join()),
            (refused: true, got: ('push', true).toString()),
          );
          expect(onCard('Allow'), findsNothing);
          expect(toastWords(tester), isEmpty);
        },
      );

      testWidgets(
        'when the push is allowed, and its PC is back, where you had denied it, '
        'then the agent gets no Allow, nothing asks, and a toast says that it was denied already.',
        (tester) async {
          api.approvalsWent['push'] = wire.ApprovalAnswer(
            outcome: wire.ApprovalOutcome.alreadyAnswered,
            allow: false,
          );
          await allows(tester);

          await isBack(tester, asks: []);

          expect(api.allows, isEmpty);
          expect(onCard('Allow'), findsNothing);
          expect(toastWords(tester), ['Retry fix', 'Already denied']);
        },
      );

      testWidgets(
        'when the push is allowed, and its PC is back, where you had allowed it, '
        'then a toast says that it was allowed already.',
        (tester) async {
          api.approvalsWent['push'] = wire.ApprovalAnswer(
            outcome: wire.ApprovalOutcome.alreadyAnswered,
            allow: true,
          );
          await allows(tester);

          await isBack(tester, asks: []);

          expect(toastWords(tester), ['Retry fix', 'Already allowed']);
        },
      );

      testWidgets(
        'when the push is allowed, its PC is back, and its word that the agent got the Allow is lost on the way, '
        'then the agent got it once, and a toast says that it was allowed already.',
        (tester) async {
          api.losesNextAllow = true;
          await allows(tester);

          await isBack(tester, asks: [pushRequest()]);
          await tester.pump(const Duration(seconds: 5));
          await settle(tester);

          expect(api.allows, [('push', true)]);
          expect(toastWords(tester), ['Retry fix', 'Already allowed']);
        },
      );

      testWidgets(
        'when the push is allowed, and its PC is back, telling its decisions, then its chats once hc told it its agents five seconds later, where you had allowed the push meanwhile, '
        'then the agent gets no second Allow, nothing asks, and a toast says that it was allowed already.',
        (tester) async {
          api.answerRefusal = wire.AgentException(
            kind: wire.AgentErrorKind.unavailable,
            message: "hc hasn't told this server its terminals yet",
          );
          await allows(tester);

          await _isBack(
            tester,
            api,
            build: 7,
            () async => api.decisionLists.last.add(decisionsOf([])),
          );
          await tester.pump(const Duration(seconds: 5));
          final refused = api.calls.any((call) => call.first == 'answer');
          api
            ..answerRefusal = null
            ..approvalsWent['push'] = wire.ApprovalAnswer(
              outcome: wire.ApprovalOutcome.alreadyAnswered,
              allow: true,
            );
          await _tells(
            tester,
            () => api.list(
              snapshotOf([
                retryFixRow(status: statusOf(wire.AgentState.working)),
              ]),
            ),
          );

          expect(
            (refused: refused, got: api.allows.length),
            (refused: true, got: 0),
          );
          expect(onCard('Allow'), findsNothing);
          expect(toastWords(tester), ['Retry fix', 'Already allowed']);
        },
      );

      testWidgets(
        'when the push is allowed, and its PC is back, its agent asking to remove the build instead, '
        'then the agent gets no Allow, the removal is asked still, and a toast says that the push is asked no longer.',
        (tester) async {
          api.approvalsWent['push'] = wire.ApprovalAnswer(
            outcome: wire.ApprovalOutcome.expired,
          );
          await allows(tester);

          await isBack(
            tester,
            asks: [
              pushRequest().copyWith(id: 'remove', summary: 'rm -rf build'),
            ],
          );

          expect(api.allows, isEmpty);
          expect(
            (
              asks: onCard('rm -rf build').evaluate().length,
              allow: onCard('Allow').evaluate().length,
            ),
            (asks: 1, allow: 1),
          );
          expect(toastWords(tester), ['Retry fix', 'It no longer asks']);
        },
      );
    },
  );
}
