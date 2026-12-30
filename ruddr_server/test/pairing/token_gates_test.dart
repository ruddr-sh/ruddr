@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/agents/owner_voice.dart';
import 'package:ruddr_server/src/refusals.dart' show yourPc;
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/proxy_stand_in.dart';

/// Every call takes a token (S446; SPEC §15): the compiled server, with a
/// fake hc core, through the client the app and the CLI use. Each class of
/// the owner's calls refuses a call and a stream that carry no token, as
/// an app built before S446 sends none before it pairs, with Serverpod's
/// bare 401 and `authenticationFailed`, and takes them with your app's.
/// An agent's token passes none of the owner's calls, and its own calls
/// take it as their bearer.
void main() {
  group(
    'Given the server with a fake hc core, your app paired with it, and an agent it launched,',
    () {
      late FakeHcCore core;
      late StartedServer server;
      late Client none;
      late Client app;
      late Client agent;
      late String agentToken;

      setUpAll(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        final terminals = FakeTerminals(core);
        terminals.onRun = (address) => terminals.status(address, 'idle');
        // No Codex: the server never runs this machine's for its models,
        // which would write its journal in the scratch home.
        final noCodex = await Directory.systemTemp.createTemp('no-codex.');
        addTearDown(() => noCodex.delete(recursive: true));
        server = await StartedServer.start(
          environment: {
            'HC_SOCKET': core.socketPath,
            'RUDDR_CODEX': '${noCodex.path}/codex',
          },
          agents: {'claude'},
        );
        addTearDown(server.stop);
        await until(() => core.connections > 0);
        final address = 'http://127.0.0.1:${server.port}/';
        none = Client(address);
        addTearDown(none.close);
        app = Client(address)
          ..authKeyProvider = PairedKey(await server.appToken);
        addTearDown(app.close);
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        await app.agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
        );
        agentToken =
            (core.calls.lastWhere((call) => call.$1 == 'terminal.run').$2['env']
                    as Map)['RUDDR_TOKEN']
                as String;
        agent = Client(address)..authKeyProvider = PairedKey(agentToken);
        addTearDown(agent.close);
      });

      test(
        'when a call to agents and a stream of agents carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.agents.descriptors()),
            await answerOf(() => none.agents.watchPauseAll().first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to calls and a stream of calls carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(
              () => none.calls.read(999999, CallType.decision, null, null),
            ),
            await answerOf(() => none.calls.watch(_place()).first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to changes carries no token, '
        'then it is refused as unauthenticated.',
        () async {
          final answer = await answerOf(() => none.changes.list());

          expect(answer, _unauthenticated);
        },
      );

      test(
        'when a call to chat and a stream of chat carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.chat.model(999999)),
            await answerOf(() => none.chat.watch(999999).first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to files and a stream of files carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.files.worktrees(999999)),
            await answerOf(
              () => none.files.watchFilesTree(999999, 'main').first,
            ),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to machine and a stream of machine carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.machine.readProviders()),
            await answerOf(() => none.machine.watch().first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to notes carries no token, '
        'then it is refused as unauthenticated.',
        () async {
          final answer = await answerOf(() => none.notes.list(999999));

          expect(answer, _unauthenticated);
        },
      );

      test(
        'when a call to roles carries no token, '
        'then it is refused as unauthenticated.',
        () async {
          final answer = await answerOf(() => none.roles.list());

          expect(answer, _unauthenticated);
        },
      );

      test(
        'when a call to terminals and a stream of terminals carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.terminals.open(999999)),
            await answerOf(() => none.terminals.watch(999999).first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to chats and a stream of chats carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.chats.rename(999999, null)),
            await answerOf(() => none.chats.watchList().first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to decisions and a stream of decisions carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.decisions.capture(999999, 'shot')),
            await answerOf(() => none.decisions.watch().first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to pages and a stream of pages carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.pages.kit()),
            await answerOf(() => none.pages.watch().first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to projects and a stream of projects carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.projects.list()),
            await answerOf(() => none.projects.watch().first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to reviews and a stream of reviews carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.reviews.changes(999999, 'README.md')),
            await answerOf(() => none.reviews.work(999999).first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to state and a stream of state carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.state.block(999999, 'Today')),
            await answerOf(() => none.state.watch(999999).first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to threads and a stream of threads carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.threads.page(999999, null)),
            await answerOf(() => none.threads.watch(999999).first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to unposted and a stream of unposted carry no token, '
        'then both are refused as unauthenticated.',
        () async {
          final answers = (
            await answerOf(() => none.unposted.drop('review')),
            await answerOf(() => none.unposted.watch(null).first),
          );

          expect(answers, (_unauthenticated, _unauthenticated));
        },
      );

      test(
        'when a call to agents and a stream of agents carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.agents.descriptors()),
            await answerOf(() => app.agents.watchPauseAll().first),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when a call to calls carries your app\'s token, '
        'then it is taken.',
        () async {
          final answer = await answerOf(
            () => app.calls.read(999999, CallType.decision, null, null),
          );

          expect(answer, _taken);
        },
      );

      test(
        'when your app watches calls with its token, '
        'then the server accepts the watch and the app can report its place.',
        () async {
          final accepted = Completer<bool>();
          final places = StreamController<AppPlace>.broadcast(
            onListen: () => accepted.complete(true),
          );
          addTearDown(places.close);
          void refused() {
            if (!accepted.isCompleted) accepted.complete(false);
          }

          // The client starts sending places after the server accepts the watch.
          final watch = app.calls
              .watch(places.stream)
              .listen(
                (_) {},
                onError: (Object _) => refused(),
                onDone: refused,
              );
          addTearDown(watch.cancel);
          final tookWatch = await untilDone(
            accepted.future,
            'the server to accept the watch, or refuse it',
          );

          expect(tookWatch, isTrue);
        },
      );

      test(
        'when a call to changes carries your app\'s token, '
        'then it is taken.',
        () async {
          final answer = await answerOf(() => app.changes.list());

          expect(answer, _taken);
        },
      );

      test(
        'when a call to chat and a stream of chat carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.chat.model(999999)),
            await answerOf(() => app.chat.watch(999999).first),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when a call to files and a stream of files carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.files.worktrees(999999)),
            await answerOf(
              () => app.files.watchFilesTree(999999, 'main').first,
            ),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when a call to machine and a stream of machine carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.machine.readProviders()),
            await answerOf(() => app.machine.watch().first),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when a call to notes carries your app\'s token, '
        'then it is taken.',
        () async {
          final answer = await answerOf(() => app.notes.list(999999));

          expect(answer, _taken);
        },
      );

      test(
        'when a call to roles carries your app\'s token, '
        'then it is taken.',
        () async {
          final answer = await answerOf(() => app.roles.list());

          expect(answer, _taken);
        },
      );

      test(
        'when a call to terminals and a stream of terminals carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.terminals.open(999999)),
            await answerOf(() => app.terminals.watch(999999).first),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when a call to chats and a stream of chats carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.chats.rename(999999, null)),
            await answerOf(() => app.chats.watchList().first),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when a call to decisions and a stream of decisions carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.decisions.capture(999999, 'shot')),
            await answerOf(() => app.decisions.watch().first),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when a call to pages and a stream of pages carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.pages.kit()),
            await answerOf(() => app.pages.watch().first),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when a call to projects and a stream of projects carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.projects.list()),
            await answerOf(() => app.projects.watch().first),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when a call to reviews and a stream of reviews carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.reviews.changes(999999, 'README.md')),
            await answerOf(() => app.reviews.work(999999).first),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when a call to state and a stream of state carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.state.block(999999, 'Today')),
            await answerOf(() => app.state.watch(999999).first),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when a call to threads and a stream of threads carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.threads.page(999999, null)),
            await answerOf(() => app.threads.watch(999999).first),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when a call to unposted and a stream of unposted carry your app\'s token, '
        'then both are taken.',
        () async {
          final answers = (
            await answerOf(() => app.unposted.drop('review')),
            await answerOf(() => app.unposted.watch(null).first),
          );

          expect(answers, (_taken, _taken));
        },
      );

      test(
        'when the agent\'s call to files and stream of machine carry its token, '
        'then both are refused as forbidden, the owner\'s alone.',
        () async {
          final answers = (
            await answerOf(() => agent.files.worktrees(999999)),
            await answerOf(() => agent.machine.watch().first),
          );

          expect(answers, (_forbidden, _forbidden));
        },
      );

      test(
        'when the agent\'s call to pages\' kit and stream of chats\' rows carry its token, '
        'then both are refused in the words for the owner\'s voice.',
        () async {
          final answers = (
            await answerOf(() => agent.pages.kit()),
            await answerOf(() => agent.chats.watchList().first),
          );

          expect(answers, (_ownersVoice, _ownersVoice));
        },
      );

      test(
        'when the agent\'s Delete of one draft of a review and of your reply to an issue carry its token, '
        'then each is refused in the words for the owner\'s voice (A670).',
        () async {
          final answers = (
            await answerOf(() => agent.unposted.dropDraft(999999, 'n1')),
            await answerOf(() => agent.unposted.dropReply(999999, 5)),
          );

          expect(answers, (_ownersVoice, _ownersVoice));
        },
      );

      test(
        'when the agent\'s Delete of an unposted row, its Undo and its stream of unposted carry its token, '
        'then each is refused in the words for the owner\'s voice.',
        () async {
          final answers = (
            await answerOf(() => agent.unposted.drop('review')),
            await answerOf(() => agent.unposted.restore('dropped')),
            await answerOf(() => agent.unposted.watch(null).first),
          );

          expect(answers, (_ownersVoice, _ownersVoice, _ownersVoice));
        },
      );

      test(
        'when the agent\'s state show carries its token, as its bearer and its argument, '
        'then it is taken.',
        () async {
          final answer = await answerOf(() => agent.state.show(agentToken));

          expect(answer, _taken);
        },
      );

      test(
        'when the agent\'s state show carries its token as its argument alone, as its CLI did before S446, '
        'then it is refused as unauthenticated.',
        () async {
          final answer = await answerOf(() => none.state.show(agentToken));

          expect(answer, _unauthenticated);
        },
      );
    },
  );

  group(
    'Given the server with a fake hc core, tailscale serve in front of it, and an agent it launched whose terminal has ended,',
    () {
      late ProxyStandIn tailnet;
      late String endedToken;

      setUpAll(() async {
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        final terminals = FakeTerminals(core);
        terminals.onRun = (address) => terminals.status(address, 'idle');
        // No Codex: the server never runs this machine's for its models,
        // which would write its journal in the scratch home.
        final noCodex = await Directory.systemTemp.createTemp('no-codex.');
        addTearDown(() => noCodex.delete(recursive: true));
        final server = await StartedServer.start(
          environment: {
            'HC_SOCKET': core.socketPath,
            'RUDDR_CODEX': '${noCodex.path}/codex',
          },
          agents: {'claude'},
        );
        addTearDown(server.stop);
        await until(() => core.connections > 0);
        final app = Client('http://127.0.0.1:${server.port}/')
          ..authKeyProvider = PairedKey(await server.appToken);
        addTearDown(app.close);
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        final launched = await app.agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
        );
        endedToken =
            (core.calls.lastWhere((call) => call.$1 == 'terminal.run').$2['env']
                    as Map)['RUDDR_TOKEN']
                as String;
        final ended = app.chats.watchList().firstWhere(
          (event) => [...?event.rows, ?event.row].any(
            (row) => row.chatId == launched.chatId && row.stopped != null,
          ),
        );
        terminals.exit(launched.id);
        await ended.timeout(const Duration(seconds: 30));
        tailnet = await ProxyStandIn.tailscaleServe(server.port);
        addTearDown(tailnet.close);
      });

      test(
        'when the ended agent\'s token reads savings through the tailnet, '
        'then it is refused, as a token works while its chat\'s agent is live or paused (SPEC §20).',
        () async {
          final client = Client('http://127.0.0.1:${tailnet.port}/')
            ..authKeyProvider = PairedKey(endedToken);
          addTearDown(client.close);

          final answer = await answerOf(() => client.ruddr.savings(7));

          expect(
            answer,
            'refused: savings can be read only on $yourPc, or with a token',
          );
        },
      );
    },
  );
}

/// What [answerOf] says of a call or stream the server's dispatch refused
/// for carrying no token, or one it doesn't take: Serverpod's bare 401, a
/// stream's `authenticationFailed`.
const _unauthenticated = 'unauthenticated';

/// ...for one whose token lacks the class's scope: a bare 403, a stream's
/// `authorizationDeclined`.
const _forbidden = 'forbidden';

/// ...for one the method took: its answer, or its own refusal of what was
/// asked, as of a chat that isn't.
const _taken = 'taken';

/// ...for one [OwnerVoice.check] refused: an agent's token in a call of
/// yours.
const _ownersVoice = 'refused: ${OwnerVoice.refusal}';

/// How the server answered [call], a call or a stream's first event.
Future<String> answerOf(Future<Object?> Function() call) async {
  try {
    await call().timeout(const Duration(seconds: 30));
    return _taken;
  } on ServerpodClientUnauthorized {
    return _unauthenticated;
  } on ServerpodClientForbidden {
    return _forbidden;
  } on AgentException catch (error) {
    return error.kind == AgentErrorKind.unauthorized
        ? 'refused: ${error.message}'
        : _taken;
  }
}

/// Where an app is, for calls' watch: Windows', in front.
Stream<AppPlace> _place() =>
    Stream.value(AppPlace(platform: DevicePlatform.windows, front: true));
