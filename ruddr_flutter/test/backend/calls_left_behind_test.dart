import 'dart:async';
import 'dart:io' show InternetAddress, ServerSocket;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/call_connections.dart' show CallConnections;
import 'package:ruddr_flutter/src/backend/server_api.dart' show ClientApi;

import '../support/iroh.dart' show until;
import '../support/local_servers.dart';
import '../support/on_phone.dart';
import '../support/pc_tls.dart';
import '../support/phone_network.dart';

// What the app has on its way as its connection goes ends there, whatever it
// carries (A638), through the app's own clients, its https and its reach, in an
// isolate of its own, to a server on the loopback: a message goes again by its
// id, a picture goes on from where it stopped, a read asks again, and a post to
// GitHub never goes by itself. What you typed is written again by its box
// (../shell/box_left_behind_test.dart).

/// How many bytes the picture is, and how many of them the PC has as its
/// connection goes.
const _picture = 6 * 1024 * 1024;
const _there = 1024 * 1024;

/// The PC on the phone's Wi-Fi, for a phone that reaches it by its tailnet.
const _wifi = '127.0.0.2';

/// A phone in front on its Wi-Fi with a call of each kind on its way: its PC
/// took each, and has answered none.
final class _OnItsWay {
  _OnItsWay._(this.network, this._port, this._pc, this.phone, this._server);

  /// By the way in there is, with its Wi-Fi's nearer than that, where nothing
  /// answers yet, for one [awayFromHome].
  static Future<_OnItsWay> begins({bool awayFromHome = false}) async {
    final server = _Server();
    final pc = await server.starts(0);
    final network = PhoneNetwork();
    final port = await network.to(pc.port);
    final phone = await StandingPhone.start(
      awayFromHome
          ? pairedOnWiFi(port, addresses: const [_wifi, '127.0.0.1'])
          : pairedOnWiFi(port),
    );
    final given = _OnItsWay._(network, port, pc, phone, server);
    given._ended = phone.makesOfEachKind(bytes: _picture);
    await server.hasEach;
    return given;
  }

  final PhoneNetwork network;
  final StandingPhone phone;

  /// Where the phone finds its PC, at each way in.
  final int _port;
  final FakeServer _pc;
  final _Server _server;
  late final Future<CallsEnded> _ended;

  /// Until the phone tried its PC again since [opened] tries.
  Future<void> triesAgain({required int opened}) => until(
    () async => (await phone.stands()).openings > opened,
    what: 'the phone to try its PC again',
  );

  Future<void> pcStops() => _pc.stop();

  Future<void> pcStarts() => _server.starts(_pc.port);

  /// The PC answers on the phone's Wi-Fi too.
  Future<void> pcAnswersOnWiFi() => _server.starts(_port, address: _wifi);

  /// GitHub answers the PC what was posted, once the PC has each of the others
  /// a second time.
  Future<void> gitHubAnswers() async {
    await _server.hasOthersAgain;
    _server.answersPost.complete(true);
  }

  /// How each ended, and what the PC has of them, once they all did.
  Future<_Left> ends() async {
    final ended = await _ended;
    return (
      ended: ended,
      sendIds: [for (final sent in _server.sends) sent['sendId']],
      posts: _server.posts.length,
      picture: _server.pictures.got.length,
      from: _server.pictures.froms,
    );
  }
}

typedef _Left = ({
  CallsEnded ended,
  List<Object?> sendIds,
  int posts,
  int picture,
  List<int> from,
});

/// The PC's server, through its restarts: it takes each call, and answers none
/// of the first of each.
final class _Server {
  final sends = <Map<String, Object?>>[];
  final drafts = <Map<String, Object?>>[];
  final reads = <Map<String, Object?>>[];
  final posts = <Map<String, Object?>>[];
  final pictures = PicturesUp(first: _there);

  /// What the first post is answered with, once it is.
  final answersPost = Completer<Object?>();

  Future<FakeServer> starts(int port, {String? address}) => fakeRuddr(
    port,
    address: address == null ? null : InternetAddress(address),
    secure: testPcSecurity(),
    readsEvery: const Duration(seconds: 1),
    pictures: pictures,
    calls: {
      '/agents/sendToChat': (sent) => _takes(sends, sent, true),
      '/chat/setDraft': (written) => _takes(drafts, written, null),
      '/changes/list': (asked) =>
          _takes(reads, asked, {'build': 'b7', 'changes': <Object>[]}),
      '/issues/post': (posted) {
        posts.add(posted);
        return posts.length == 1 ? answersPost.future : true;
      },
    },
  );

  Future<Object?> _takes(
    List<Map<String, Object?>> among,
    Map<String, Object?> call,
    Object? answer,
  ) {
    among.add(call);
    return among.length == 1
        ? Completer<Object?>().future
        : Future.value(answer);
  }

  /// Once it has the first of each.
  Future<void> get hasEach async {
    await pictures.onItsWay;
    await until(
      () => [sends, drafts, reads, posts].every((each) => each.isNotEmpty),
      what: 'a call of each kind to get there',
    );
  }

  /// Once it has a second of each but the post, the picture whole.
  Future<void> get hasOthersAgain => until(
    () =>
        [sends, reads].every((each) => each.length > 1) &&
        pictures.got.length == _picture,
    what: 'each call that goes again to get there',
  );
}

/// The longest any of [ended] took.
Duration _longest(CallsEnded ended) =>
    _longer(_longestButThePost(ended), ended.post.took);

/// The longest any of [ended] took that goes again by itself.
Duration _longestButThePost(CallsEnded ended) => [
  ended.send,
  ended.draft,
  ended.picture,
  ended.read,
].map((each) => each.took).reduce(_longer);

Duration _longer(Duration one, Duration other) => one > other ? one : other;

void main() {
  setUpAll(reachLoopback);

  test('Given a post to GitHub on its way to a PC that says nothing, '
      'when it ends with no answer, '
      'then its connection ends with it.', () async {
    final asked = Completer<void>();
    final ended = Completer<void>();
    final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(silent.close);
    silent.listen(
      (connection) => connection.listen(
        (_) {
          if (!asked.isCompleted) asked.complete();
        },
        onError: (Object _) {},
        onDone: ended.complete,
      ),
    );
    final api = ClientApi.at(Uri.parse('http://127.0.0.1:${silent.port}/'));
    addTearDown(api.close);
    final post = api
        .postIssueReply(1, 7, 'Mended.')
        .then<Object?>((_) => 'answered', onError: (Object error) => error);
    await asked.future.timeout(const Duration(seconds: 20));

    await post;

    await expectLater(
      ended.future.timeout(const Duration(seconds: 10)),
      completes,
    );
  });

  group(
    'Given a phone at home, a message, a draft, a picture, a read and a post to GitHub on their way, each of which its PC has and none of which it answered,',
    () {
      group('when its network goes and is back a moment later,', () {
        late _Left left;

        setUpAll(() async {
          final given = await _OnItsWay.begins();
          final (:openings, everLost: _, host: _, leftAnywhere: _) = await given
              .phone
              .stands();
          given.network.goes();
          await given.triesAgain(opened: openings);
          given.network.returns();
          left = await given.ends();
        });

        test('then the message went again under its id, and was answered.', () {
          expect(
            (
              answered: left.ended.send.answered,
              went: left.sendIds.length,
              ids: left.sendIds.toSet().length,
            ),
            (answered: true, went: 2, ids: 1),
          );
        });

        test("then the draft's write ended with no answer.", () {
          expect(left.ended.draft.noAnswer, isTrue);
        });

        test(
          'then the picture went on from where it stopped, and is there whole, each of its bytes once.',
          () {
            expect(
              (
                answered: left.ended.picture.answered,
                there: left.picture,
                tries: left.from.length,
                fromItsStart: left.from.last == 0,
              ),
              (answered: true, there: _picture, tries: 2, fromItsStart: false),
            );
          },
        );

        test('then the read was answered.', () {
          expect(left.ended.read.answered, isTrue);
        });

        test(
          'then the post to GitHub ended with no answer, and went once.',
          () {
            expect(
              (noAnswer: left.ended.post.noAnswer, went: left.posts),
              (noAnswer: true, went: 1),
            );
          },
        );

        test('then none waited as long as a call waits for its answer.', () {
          expect(_longest(left.ended), lessThan(CallConnections.callWithin));
        });
      });

      group('when it moves to another network,', () {
        late _Left left;

        setUpAll(() async {
          final given = await _OnItsWay.begins();
          given.network.changes();
          await given.phone.networkChanges();
          left = await given.ends();
        });

        test('then the message went again under its id, and was answered.', () {
          expect(
            (
              answered: left.ended.send.answered,
              went: left.sendIds.length,
              ids: left.sendIds.toSet().length,
            ),
            (answered: true, went: 2, ids: 1),
          );
        });

        test("then the draft's write ended with no answer.", () {
          expect(left.ended.draft.noAnswer, isTrue);
        });

        test(
          'then the picture went on from where it stopped, and is there whole, each of its bytes once.',
          () {
            expect(
              (
                answered: left.ended.picture.answered,
                there: left.picture,
                tries: left.from.length,
                fromItsStart: left.from.last == 0,
              ),
              (answered: true, there: _picture, tries: 2, fromItsStart: false),
            );
          },
        );

        test('then the read was answered.', () {
          expect(left.ended.read.answered, isTrue);
        });

        test(
          'then the post to GitHub ended with no answer, and went once.',
          () {
            expect(
              (noAnswer: left.ended.post.noAnswer, went: left.posts),
              (noAnswer: true, went: 1),
            );
          },
        );

        test('then none waited as long as a call waits for its answer.', () {
          expect(_longest(left.ended), lessThan(CallConnections.callWithin));
        });
      });

      group(
        'when it joins its Wi-Fi, where its PC answers, the way it came by silent since,',
        () {
          late _Left left;

          setUpAll(() async {
            final given = await _OnItsWay.begins(awayFromHome: true);
            given.network.changes();
            await given.pcAnswersOnWiFi();
            await given.phone.networkChanges();
            left = await given.ends();
          });

          test(
            'then the message went again under its id, and was answered.',
            () {
              expect(
                (
                  answered: left.ended.send.answered,
                  went: left.sendIds.length,
                  ids: left.sendIds.toSet().length,
                ),
                (answered: true, went: 2, ids: 1),
              );
            },
          );

          test("then the draft's write ended with no answer.", () {
            expect(left.ended.draft.noAnswer, isTrue);
          });

          test(
            'then the picture went on from where it stopped, and is there whole, each of its bytes once.',
            () {
              expect(
                (
                  answered: left.ended.picture.answered,
                  there: left.picture,
                  tries: left.from.length,
                  fromItsStart: left.from.last == 0,
                ),
                (
                  answered: true,
                  there: _picture,
                  tries: 2,
                  fromItsStart: false,
                ),
              );
            },
          );

          test('then the read was answered.', () {
            expect(left.ended.read.answered, isTrue);
          });

          test(
            'then the post to GitHub ended with no answer, and went once.',
            () {
              expect(
                (noAnswer: left.ended.post.noAnswer, went: left.posts),
                (noAnswer: true, went: 1),
              );
            },
          );

          test(
            'then none but the post waited as long as a call waits for its answer.',
            () {
              expect(
                _longestButThePost(left.ended),
                lessThan(CallConnections.callWithin),
              );
            },
          );
        },
      );

      group(
        'when it joins its Wi-Fi, where its PC answers, and GitHub then answers the PC what was posted by the way it came,',
        () {
          late _Left left;

          setUpAll(() async {
            final given = await _OnItsWay.begins(awayFromHome: true);
            await given.pcAnswersOnWiFi();
            await given.phone.networkChanges();
            await given.gitHubAnswers();
            left = await given.ends();
          });

          test('then the post to GitHub was answered, having gone once.', () {
            expect(
              (answered: left.ended.post.answered, went: left.posts),
              (answered: true, went: 1),
            );
          });

          test(
            'then the message went again under its id, and was answered.',
            () {
              expect(
                (
                  answered: left.ended.send.answered,
                  went: left.sendIds.length,
                  ids: left.sendIds.toSet().length,
                ),
                (answered: true, went: 2, ids: 1),
              );
            },
          );
        },
      );

      group("when its PC's server restarts,", () {
        late _Left left;

        setUpAll(() async {
          final given = await _OnItsWay.begins();
          final (:openings, everLost: _, host: _, leftAnywhere: _) = await given
              .phone
              .stands();
          await given.pcStops();
          await given.triesAgain(opened: openings);
          await given.pcStarts();
          left = await given.ends();
        });

        test('then the message went again under its id, and was answered.', () {
          expect(
            (
              answered: left.ended.send.answered,
              went: left.sendIds.length,
              ids: left.sendIds.toSet().length,
            ),
            (answered: true, went: 2, ids: 1),
          );
        });

        test("then the draft's write ended with no answer.", () {
          expect(left.ended.draft.noAnswer, isTrue);
        });

        test(
          'then the picture went on from where it stopped, and is there whole, each of its bytes once.',
          () {
            expect(
              (
                answered: left.ended.picture.answered,
                there: left.picture,
                tries: left.from.length,
                fromItsStart: left.from.last == 0,
              ),
              (answered: true, there: _picture, tries: 2, fromItsStart: false),
            );
          },
        );

        test('then the read was answered.', () {
          expect(left.ended.read.answered, isTrue);
        });

        test(
          'then the post to GitHub ended with no answer, and went once.',
          () {
            expect(
              (noAnswer: left.ended.post.noAnswer, went: left.posts),
              (noAnswer: true, went: 1),
            );
          },
        );

        test('then none waited as long as a call waits for its answer.', () {
          expect(_longest(left.ended), lessThan(CallConnections.callWithin));
        });
      });
    },
  );
}
