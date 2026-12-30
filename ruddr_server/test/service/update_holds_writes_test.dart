@Timeout(Duration(minutes: 5))
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/picture_calls.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../chats/support/pictures_kept.dart' show photoOf;
import '../hc/support/waits.dart' show untilDone;
import 'support/agent_pc.dart';
import 'support/linux_pc.dart';

/// What you do while an update's server starts is done once that update is,
/// and never told as done by a server that's then taken back with its data
/// (S871; S814): this checkout's install.sh and server on a scratch PC
/// ([AgentPc]), your device asking as the app does, each thing by its id.
void main() {
  /// The six things you do on [device], as the app asks them, all at once: a
  /// message to [atlas], an answer to [table], a note on [mooring], a draft
  /// with [picture] in [tide]'s box, the Allow? of [ask], and a new chat in
  /// [delta].
  List<Future<Object?>> youDo(
    Client device, {
    required int atlas,
    required int tide,
    required int table,
    required int mooring,
    required Uint8List picture,
    required String ask,
    required String delta,
  }) {
    final pictures = PictureCalls(
      () => device,
      silence: const Duration(minutes: 2),
    );
    addTearDown(pictures.close);
    return [
      device.agents.sendToChat(atlas, 'Is the tide in?', sendId: 'message'),
      device.decisions.answer(table, 1, ['A'], null, sendId: 'answer'),
      device.decisions.note(
        mooring,
        1,
        'q',
        'The bay is shallow.',
        sendId: 'note',
      ),
      pictures
          .putUp('tide.png', picture)
          .then(
            (id) => device.chat.setDraft(
              tide,
              'High water at',
              images: [DraftImage(id: id, name: 'tide.png')],
            ),
          ),
      device.approvals.answer(ask, true),
      device.agents.launch(
        LaunchRequest(kind: AgentKind.claude, cwd: delta),
        sendId: 'new-chat',
      ),
    ];
  }

  group(
    'Given Ruddr installed with three agents, one whose "Which tide table?" and "Which mooring?" wait for you and one that waits for your Allow? of "ls -la", '
    'and an update that adds a table to your data, its server taking calls and not yet able to say that it answers,',
    () {
      late AgentPc pc;
      late int atlas;
      late int tide;
      late int table;
      late int mooring;
      late String ask;
      late Process install;

      setUpAll(() async {
        pc = await AgentPc.installed('writes-wait');
        atlas = await pc.startAgent('atlas');
        tide = await pc.startAgent('tide');
        await pc.startAgent('harbor');
        table = await pc.opensDecision(
          'harbor',
          topic: 'tides',
          markdown: _question('Which tide table?'),
        );
        mooring = await pc.opensDecision(
          'harbor',
          topic: 'moorings',
          markdown: _question('Which mooring?'),
        );
        ask = await pc.asksToRun('tide', tide, 'ls -la');
        install = await pc.startUpdate();
      });

      group(
        'when you do six things, another device sends a message and goes away, and you open the list and a chat, '
        'and the server then says that it answers, and the other device sends its message again,',
        () {
          late List<String> listed;
          late List<String?> read;
          late List<Object?> answeredBefore;
          late Ran installed;
          late DecisionViewEvent answered;
          late DecisionViewEvent noted;
          late ChatDraft draft;
          late List<String> newChats;

          setUpAll(() async {
            final delta = pc.folder('delta');
            final device = pc.device();
            final before = <Object?>[];
            final yours = [
              for (final does in youDo(
                device,
                atlas: atlas,
                tide: tide,
                table: table,
                mooring: mooring,
                picture: photoOf(40, 30),
                ask: ask,
                delta: delta,
              ))
                does.then(before.add),
            ];
            final other = pc.device();
            unawaited(
              other.agents
                  .sendToChat(atlas, 'And the ferry?', sendId: 'other')
                  .then<void>(before.add, onError: (Object _) {}),
            );

            listed = [for (final row in await _listOf(device)) row.cwd];
            final page = await untilDone(device.chat.page(atlas), 'the chat');
            read = [for (final item in page.items) item.text];
            other.close();
            answeredBefore = [...before];

            await pc.saysItAnswers();
            installed = await LinuxPc.ranOf(install);
            await untilDone(Future.wait(yours), 'what you did');
            await pc.device().agents.sendToChat(
              atlas,
              'And the ferry?',
              sendId: 'other',
            );
            await pc.untilTyped('atlas', 'Is the tide in?');
            await pc.untilTyped('atlas', 'And the ferry?');

            answered = await _decision(device, table);
            noted = await _decision(device, mooring);
            draft = (await device.chat.model(tide)).draft;
            newChats = await _chatsIn(device, delta);
          });

          test('then the list and the chat came while the update went on.', () {
            expect(listed, hasLength(3));
            expect(read, contains('Ready.'));
          });

          test('then nothing you did was answered before it was done.', () {
            expect(answeredBefore, isEmpty);
          });

          test('then the update is in.', () {
            expect(
              [installed.code, pc.pc.versions()],
              [0, LinuxPc.wholeOf('new')],
              reason: pc.pc.systemd.journal,
            );
          });

          test('then your message went in once.', () {
            expect(_times(pc, 'atlas', 'Is the tide in?'), 1);
          });

          test('then the other device\'s message went in once.', () {
            expect(_times(pc, 'atlas', 'And the ferry?'), 1);
          });

          test('then your answer is there once.', () {
            expect(_entries(answered, 'answer'), [
              ['A'],
            ]);
          });

          test('then your note is there once.', () {
            expect(_entries(noted, 'note'), ['The bay is shallow.']);
          });

          test('then your draft is there with its picture.', () {
            expect(
              [
                draft.text,
                for (final image in [...?draft.images]) image.name,
              ],
              ['High water at', 'tide.png'],
            );
          });

          test('then your Allow? went in once.', () {
            expect(pc.answered, [(ask, 'allow')]);
          });

          test('then your new chat started once.', () {
            expect(newChats, hasLength(1));
            expect(_starts(pc, 'delta'), 1);
          });
        },
      );
    },
  );

  group(
    'Given Ruddr installed with three agents, one whose "Which tide table?" and "Which mooring?" wait for you and one that waits for your Allow? of "ls -la", '
    'and an update that adds a table to your data, whose server takes calls and then ends before its start is through,',
    () {
      late AgentPc pc;
      late int atlas;
      late int tide;
      late int table;
      late int mooring;
      late String ask;
      late Process install;

      setUpAll(() async {
        pc = await AgentPc.installed('taken-back');
        atlas = await pc.startAgent('atlas');
        tide = await pc.startAgent('tide');
        await pc.startAgent('harbor');
        table = await pc.opensDecision(
          'harbor',
          topic: 'tides',
          markdown: _question('Which tide table?'),
        );
        mooring = await pc.opensDecision(
          'harbor',
          topic: 'moorings',
          markdown: _question('Which mooring?'),
        );
        ask = await pc.asksToRun('tide', tide, 'ls -la');
        install = await pc.startUpdate();
      });

      group(
        'when you do six things as it starts, '
        'and your device sends each again to the server that comes back,',
        () {
          late List<Object?> told;
          late Ran installed;
          late DecisionViewEvent answered;
          late DecisionViewEvent noted;
          late ChatDraft draft;
          late List<String> newChats;

          setUpAll(() async {
            final delta = pc.folder('delta');
            final device = pc.device();
            List<Future<Object?>> yours(Client device) => youDo(
              device,
              atlas: atlas,
              tide: tide,
              table: table,
              mooring: mooring,
              picture: photoOf(40, 30),
              ask: ask,
              delta: delta,
            );
            told = [];
            final first = [
              for (final does in yours(device))
                does.then<void>(told.add, onError: (Object _) {}),
            ];
            // What reads is answered meanwhile, asked after them all.
            await _listOf(device);
            await untilDone(device.chat.page(atlas), 'the chat');
            await pc.serverEnds();
            await untilDone(Future.wait(first), 'what you did to end');
            installed = await LinuxPc.ranOf(install);

            final again = pc.device();
            await untilDone(Future.wait(yours(again)), 'what you did again');
            await pc.untilTyped('atlas', 'Is the tide in?');

            answered = await _decision(again, table);
            noted = await _decision(again, mooring);
            draft = (await again.chat.model(tide)).draft;
            newChats = await _chatsIn(again, delta);
          });

          test(
            'then the first server told none of them as taken, and the update was taken back.',
            () {
              expect(
                [told, installed.code, pc.pc.versions()],
                [isEmpty, 1, LinuxPc.wholeOf('old')],
                reason: pc.pc.systemd.journal,
              );
            },
          );

          test('then your message went in once.', () {
            expect(_times(pc, 'atlas', 'Is the tide in?'), 1);
          });

          test('then your answer is there once.', () {
            expect(_entries(answered, 'answer'), [
              ['A'],
            ]);
          });

          test('then your note is there once.', () {
            expect(_entries(noted, 'note'), ['The bay is shallow.']);
          });

          test('then your draft is there with its picture.', () {
            expect(
              [
                draft.text,
                for (final image in [...?draft.images]) image.name,
              ],
              ['High water at', 'tide.png'],
            );
          });

          test('then your Allow? went in once.', () {
            expect(pc.answered, [(ask, 'allow')]);
          });

          test('then your new chat started once.', () {
            expect(newChats, hasLength(1));
            expect(_starts(pc, 'delta'), 1);
          });
        },
      );
    },
  );
}

/// The decision that asks [words], with two options.
String _question(String words) =>
    '''
# $words
## A. The near one {rec}
It comes first.
## B. The far one
It's calmer.
''';

/// How often [words] were typed to the agent in the folder [name].
int _times(AgentPc pc, String name, String words) =>
    pc.typed.where((it) => it == (pc.folder(name), words)).length;

/// How many agents hc started in the folder [name].
int _starts(AgentPc pc, String name) =>
    pc.started.where((folder) => folder == pc.folder(name)).length;

/// What [view]'s thread holds that was sent with the id [sendId]: each
/// answer's options, each note's words.
List<Object?> _entries(DecisionViewEvent view, String sendId) => [
  for (final entry in view.thread!)
    if (entry.sendId == sendId) entry.options ?? entry.text,
];

/// Your list's rows, as a device that opens it has them.
Future<List<ChatListRow>> _listOf(Client device) async {
  final list = await untilDone(
    device.chats.watchList().firstWhere((event) => event.rows != null),
    'the list',
  );
  return list.rows!;
}

/// The folders of the chats your list has in [folder].
Future<List<String>> _chatsIn(Client device, String folder) async => [
  for (final row in await _listOf(device))
    if (row.cwd == folder) row.cwd,
];

/// The decision [id] as a device that opens it has it.
Future<DecisionViewEvent> _decision(Client device, int id) =>
    untilDone(device.decisions.get(id, null).first, 'the decision');
