import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/anywhere_ways.dart';
import '../support/iroh.dart' show until;
import '../support/local_servers.dart';
import '../support/on_phone.dart';
import '../support/pc_tls.dart';

/// A phone that changes networks looks for its nearest way again (A435;
/// anywhere.md, *What it is*: "The phone tries your Wi-Fi, then your
/// tailnet, then Anywhere"): its tailnet and Anywhere go on as it comes
/// home, so it loses no stream there to look by. Each phone stands in an
/// isolate of its own, its PC's ways in test servers over https on the
/// loopback, and the one behind a stand-in of Anywhere, each answering with
/// its own build.
void main() {
  setUp(reachLoopback);

  late int port;

  setUp(() async {
    [port] = await freePorts(1);
  });

  group(
    "Given a phone on mobile data that keeps Studio-PC, its Wi-Fi's way in at 127.0.0.2 and its tailnet's at 127.0.0.1, neither answering, and watches its machine through Anywhere,",
    () {
      late StandingPhone phone;
      late Completer<void> posted;
      late Completer<void> answersPost;
      late int posts;
      late List<String> order;
      late Completer<void> anywhereEnds;

      setUp(() async {
        // This test's own: a connection of the one before may end only now.
        final said = order = [];
        final ends = anywhereEnds = Completer();
        final ended = StreamController<void>(sync: true)
          ..stream.listen((_) {
            said.add("Anywhere's connection ends");
            if (!ends.isCompleted) ends.complete();
          });
        posted = Completer();
        answersPost = Completer();
        posts = 0;
        final behind = (await fakeRuddr(
          0,
          build: 'anywhere',
          secure: testPcSecurity(),
          ended: ended,
          calls: {
            '/issues/post': (_) async {
              posts++;
              posted.complete();
              await answersPost.future.timeout(const Duration(seconds: 20));
              return true;
            },
          },
          tells: {
            'chats.watchList': wire.ChatListEvent(
              kind: wire.ChatListEventKind.snapshot,
            ),
            'machine.signInSubscription': wire.TerminalEvent(
              kind: wire.TerminalEventKind.size,
              cols: 80,
              rows: 24,
            ),
          },
        )).port;
        phone = await StandingPhone.start(
          MemoryTokens(
            'phone-token',
            PairedPc(
              addresses: const ['127.0.0.2', '127.0.0.1'],
              port: port,
              key: testPcKey,
              name: 'Studio-PC',
              endpointId: testServerId,
            ),
          ),
          anywhere: _through(behind),
        );
      });

      group('when it joins its Wi-Fi, where the PC answers,', () {
        late String answered;
        late PhoneStands stands;

        setUp(() async {
          await fakeRuddr(
            port,
            build: 'wifi',
            address: InternetAddress('127.0.0.2'),
            secure: testPcSecurity(),
          );
          await phone.networkChanges();
          await phone.untilHeard(2);
          answered = await phone.answeredBy();
          stands = await phone.stands();
        });

        test("then its calls go to the Wi-Fi's.", () {
          expect((stands.host, answered), ('127.0.0.2', 'wifi'));
        });

        test(
          'then its watch was opened there once, the PC never out of reach.',
          () {
            expect(
              (openings: stands.openings, everLost: stands.everLost),
              (openings: 2, everLost: false),
            );
          },
        );

        test('then it leaves Anywhere.', () {
          expect(stands.leftAnywhere, 1);
        });
      });

      group('when its tailnet comes up, where the PC answers,', () {
        late String answered;
        late PhoneStands stands;

        setUp(() async {
          await fakeRuddr(
            port,
            build: 'tailnet',
            address: InternetAddress('127.0.0.1'),
            secure: testPcSecurity(),
          );
          await phone.networkChanges();
          await phone.untilHeard(2);
          answered = await phone.answeredBy();
          stands = await phone.stands();
        });

        test("then its calls go to the tailnet's.", () {
          expect((stands.host, answered), ('127.0.0.1', 'tailnet'));
        });

        test('then the PC was never out of reach.', () {
          expect(stands.everLost, isFalse);
        });

        test('then it leaves Anywhere.', () {
          expect(stands.leftAnywhere, 1);
        });
      });

      group(
        "when it joins another's Wi-Fi, where another machine answers at the PC's address,",
        () {
          late String answered;
          late PhoneStands stands;

          setUp(() async {
            final twice = Completer<void>();
            var looks = 0;
            await fakeRuddr(
              port,
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
              takes: () async {
                if (++looks == 2) twice.complete();
                return false;
              },
            );
            // One look at a time: the second asks once the first has ended.
            await phone.networkChanges(times: 2);
            await twice.future.timeout(const Duration(seconds: 20));
            answered = await phone.answeredBy();
            stands = await phone.stands();
          });

          test(
            'then nothing changes: its calls and the watch it had go on through Anywhere, the PC never out of reach.',
            () {
              expect(
                (answered: answered, stands: stands),
                (
                  answered: 'anywhere',
                  stands: (
                    host: PhoneWays.anywhere.host,
                    openings: 1,
                    everLost: false,
                    leftAnywhere: 0,
                  ),
                ),
              );
            },
          );
        },
      );

      group(
        "when it joins its Wi-Fi, where the PC answers its calls and is slow to take its streams' connection,",
        () {
          late Completer<void> takesIt;

          setUp(() async {
            final asked = Completer<void>();
            takesIt = Completer();
            await fakeRuddr(
              port,
              build: 'wifi',
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
              upgrades: () {
                asked.complete();
                return takesIt.future;
              },
            );
            await phone.networkChanges();
            await asked.future.timeout(const Duration(seconds: 20));
          });

          group('and it has yet to take it,', () {
            late String answered;
            late PhoneStands stands;

            setUp(() async {
              answered = await phone.answeredBy();
              stands = await phone.stands();
            });

            test(
              'then its calls and the watch it had go on through Anywhere.',
              () {
                expect(
                  (answered: answered, stands: stands),
                  (
                    answered: 'anywhere',
                    stands: (
                      host: PhoneWays.anywhere.host,
                      openings: 1,
                      everLost: false,
                      leftAnywhere: 0,
                    ),
                  ),
                );
              },
            );
          });

          group('and it then takes it,', () {
            late String answered;
            late PhoneStands stands;

            setUp(() async {
              takesIt.complete();
              await phone.untilHeard(2);
              answered = await phone.answeredBy();
              stands = await phone.stands();
            });

            test("then its calls and its watch go to the Wi-Fi's.", () {
              expect(
                (answered: answered, stands: stands),
                (
                  answered: 'wifi',
                  stands: (
                    host: '127.0.0.2',
                    openings: 2,
                    everLost: false,
                    leftAnywhere: 1,
                  ),
                ),
              );
            });
          });
        },
      );

      group(
        "when it joins its Wi-Fi, where the PC, of a later version, refuses the machine's watch in a way this app can't read (A778),",
        () {
          late String answered;
          late PhoneStands stands;

          setUp(() async {
            // The look's own opening, then the app's watch, once it moved.
            final twice = Completer<void>();
            var openings = 0;
            final opened = StreamController<OpenedStream>(sync: true)
              ..stream.listen((_) {
                if (++openings == 2) twice.complete();
              });
            await fakeRuddr(
              port,
              build: 'wifi',
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
              opened: opened,
              tells: {'machine.watch': const LaterRefusal()},
            );
            await phone.networkChanges();
            await twice.future.timeout(const Duration(seconds: 20));
            answered = await phone.answeredBy();
            stands = await phone.stands();
          });

          test("then its calls and its streams go to the Wi-Fi's.", () {
            expect((stands.host, answered), ('127.0.0.2', 'wifi'));
          });
        },
      );

      group(
        "when it joins its Wi-Fi, where the PC answers its calls and never takes its streams' connection, and its network changes again,",
        () {
          late String answered;
          late PhoneStands stands;

          setUp(() async {
            final twice = Completer<void>();
            var looks = 0;
            await fakeRuddr(
              port,
              build: 'wifi',
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
              stallsStreams: true,
              takes: () async {
                if (++looks == 2) twice.complete();
                return true;
              },
            );
            // The second look asks once the first gave the streams up.
            await phone.networkChanges(times: 2);
            await twice.future.timeout(const Duration(seconds: 20));
            answered = await phone.answeredBy();
            stands = await phone.stands();
          });

          test(
            'then its calls and the watch it had go on through Anywhere.',
            () {
              expect(
                (answered: answered, stands: stands),
                (
                  answered: 'anywhere',
                  stands: (
                    host: PhoneWays.anywhere.host,
                    openings: 1,
                    everLost: false,
                    leftAnywhere: 0,
                  ),
                ),
              );
            },
          );
        },
      );

      group(
        "when it joins its Wi-Fi with its chats watched too, where the PC takes 4 seconds to open their watch,",
        () {
          setUp(() async {
            await phone.watchesChats();
            await fakeRuddr(
              port,
              build: 'wifi',
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
              opens: (stream) async {
                if (stream.endpoint != 'chats') return;
                await _after(const Duration(seconds: 4));
                order.add("its chats open on the Wi-Fi's");
              },
              tells: {
                'chats.watchList': wire.ChatListEvent(
                  kind: wire.ChatListEventKind.snapshot,
                ),
              },
            );
            await phone.networkChanges();
            await anywhereEnds.future.timeout(const Duration(seconds: 20));
          });

          test(
            "then Anywhere's connection stands until its chats are open there, and is gone after.",
            () {
              expect(order, [
                "its chats open on the Wi-Fi's",
                "Anywhere's connection ends",
              ]);
            },
          );
        },
      );

      group(
        "when its tailnet comes up with its chats watched too, where the PC takes 4 seconds to open their watch, and 2 seconds later it joins its Wi-Fi, where the PC takes 4 seconds again,",
        () {
          setUp(() async {
            await phone.watchesChats();
            final asked = Completer<void>();
            await fakeRuddr(
              port,
              build: 'tailnet',
              address: InternetAddress('127.0.0.1'),
              secure: testPcSecurity(),
              opens: (stream) async {
                if (stream.endpoint != 'chats') return;
                asked.complete();
                await _after(const Duration(seconds: 4));
              },
              tells: {
                'chats.watchList': wire.ChatListEvent(
                  kind: wire.ChatListEventKind.snapshot,
                ),
              },
            );
            await phone.networkChanges();
            await asked.future.timeout(const Duration(seconds: 20));
            await _after(const Duration(seconds: 2));
            await fakeRuddr(
              port,
              build: 'wifi',
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
              opens: (stream) async {
                if (stream.endpoint != 'chats') return;
                await _after(const Duration(seconds: 4));
                order.add("its chats open on the Wi-Fi's");
              },
              tells: {
                'chats.watchList': wire.ChatListEvent(
                  kind: wire.ChatListEventKind.snapshot,
                ),
              },
            );
            await phone.networkChanges();
            await anywhereEnds.future.timeout(const Duration(seconds: 20));
          });

          test(
            "then Anywhere's connection stands until its chats are open on the Wi-Fi's, and is gone after.",
            () {
              expect(order, [
                "its chats open on the Wi-Fi's",
                "Anywhere's connection ends",
              ]);
            },
          );
        },
      );

      group(
        'when it joins its Wi-Fi, where the PC answers, as a reply of yours for GitHub is on its way, and the PC then posts it,',
        () {
          late bool answered;
          late String next;

          setUp(() async {
            final posting = phone.posts();
            await posted.future.timeout(const Duration(seconds: 20));
            await fakeRuddr(
              port,
              build: 'wifi',
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
            );
            await phone.networkChanges();
            await phone.untilHeard(2);
            next = await phone.answeredBy();
            answersPost.complete();
            answered = await posting;
          });

          test('then the reply was answered, having gone once.', () {
            expect((answered, posts), (true, 1));
          });

          test("then the calls after it go to the Wi-Fi's.", () {
            expect(next, 'wifi');
          });
        },
      );

      group(
        "when it joins its Wi-Fi, where the PC answers, as you sign in to Claude's subscription on it,",
        () {
          late bool signInGoesOn;
          late String next;

          setUp(() async {
            await phone.signsIn();
            await fakeRuddr(
              port,
              build: 'wifi',
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
            );
            await phone.networkChanges();
            await phone.untilHeard(2);
            next = await phone.answeredBy();
            signInGoesOn = await phone.signInGoesOn();
          });

          test('then the sign-in goes on, as its end would end it.', () {
            expect(signInGoesOn, isTrue);
          });

          test("then its calls go to the Wi-Fi's.", () {
            expect(next, 'wifi');
          });
        },
      );

      group(
        "when its network changes three times while the first look at its Wi-Fi's is under way, which another answers, and the PC answers there after,",
        () {
          late int looks;
          late int atOnce;
          late PhoneStands stands;

          setUp(() async {
            looks = 0;
            atOnce = 0;
            var now = 0;
            final looked = Completer<void>();
            final answers = Completer<void>();
            await fakeRuddr(
              port,
              build: 'wifi',
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
              takes: () async {
                final look = ++looks;
                atOnce = ++now > atOnce ? now : atOnce;
                if (look == 1) {
                  looked.complete();
                  await answers.future.timeout(const Duration(seconds: 20));
                }
                now--;
                return look > 1;
              },
            );
            await phone.networkChanges(times: 3);
            await looked.future.timeout(const Duration(seconds: 20));
            answers.complete();
            await phone.untilHeard(2);
            stands = await phone.stands();
          });

          test('then one look more follows it, never two at once.', () {
            expect((looks: looks, atOnce: atOnce), (looks: 2, atOnce: 1));
          });

          test("then its calls go to the Wi-Fi's.", () {
            expect(stands.host, '127.0.0.2');
          });
        },
      );

      group(
        "when its tailnet comes up, where the PC answers while its Wi-Fi's has yet to, its network changes again, and the Wi-Fi's then answers,",
        () {
          late int askedWhileUnanswered;
          late PhoneStands stands;

          setUp(() async {
            askedWhileUnanswered = 0;
            final asked = Completer<void>();
            final answers = Completer<void>();
            await fakeRuddr(
              port,
              build: 'wifi',
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
              takes: () async {
                if (!asked.isCompleted) {
                  asked.complete();
                  await answers.future.timeout(const Duration(seconds: 20));
                } else if (!answers.isCompleted) {
                  askedWhileUnanswered++;
                }
                return true;
              },
            );
            await fakeRuddr(
              port,
              build: 'tailnet',
              address: InternetAddress('127.0.0.1'),
              secure: testPcSecurity(),
            );
            await phone.networkChanges();
            await asked.future.timeout(const Duration(seconds: 20));
            await phone.untilHeard(2);
            await phone.networkChanges();
            await _reaches('127.0.0.2', port);
            // The test's own connection.
            askedWhileUnanswered--;
            answers.complete();
            await phone.untilHeard(3);
            stands = await phone.stands();
          });

          test("then the Wi-Fi's was asked one look at a time.", () {
            expect(askedWhileUnanswered, 0);
          });

          test("then its calls go to the Wi-Fi's.", () {
            expect(stands.host, '127.0.0.2');
          });
        },
      );
    },
  );

  group(
    "Given a phone away from home that keeps Studio-PC, its Wi-Fi's way in at 127.0.0.2, not answering, and its tailnet's at 127.0.0.1, where it watches its machine,",
    () {
      late StandingPhone phone;

      setUp(() async {
        await fakeRuddr(
          port,
          build: 'tailnet',
          address: InternetAddress('127.0.0.1'),
          secure: testPcSecurity(),
        );
        phone = await StandingPhone.start(
          MemoryTokens(
            'phone-token',
            PairedPc(
              addresses: const ['127.0.0.2', '127.0.0.1'],
              port: port,
              key: testPcKey,
              name: 'Studio-PC',
              endpointId: testServerId,
            ),
          ),
        );
      });

      group('when it joins its Wi-Fi, where the PC answers,', () {
        late String answered;
        late PhoneStands stands;

        setUp(() async {
          await fakeRuddr(
            port,
            build: 'wifi',
            address: InternetAddress('127.0.0.2'),
            secure: testPcSecurity(),
          );
          await phone.networkChanges();
          await phone.untilHeard(2);
          answered = await phone.answeredBy();
          stands = await phone.stands();
        });

        test("then its calls go to the Wi-Fi's.", () {
          expect((stands.host, answered), ('127.0.0.2', 'wifi'));
        });

        test('then the PC was never out of reach.', () {
          expect(stands.everLost, isFalse);
        });
      });

      group(
        "when it joins another's Wi-Fi, where another machine answers at the PC's address,",
        () {
          late String answered;
          late PhoneStands stands;

          setUp(() async {
            final twice = Completer<void>();
            var looks = 0;
            await fakeRuddr(
              port,
              address: InternetAddress('127.0.0.2'),
              secure: testPcSecurity(),
              takes: () async {
                if (++looks == 2) twice.complete();
                return false;
              },
            );
            // One look at a time: the second asks once the first has ended.
            await phone.networkChanges(times: 2);
            await twice.future.timeout(const Duration(seconds: 20));
            answered = await phone.answeredBy();
            stands = await phone.stands();
          });

          test('then its calls and the watch it had go on on the tailnet.', () {
            expect(
              (
                answered: answered,
                host: stands.host,
                openings: stands.openings,
                lost: stands.everLost,
              ),
              (
                answered: 'tailnet',
                host: '127.0.0.1',
                openings: 1,
                lost: false,
              ),
            );
          });
        },
      );
    },
  );

  group(
    "Given a phone that lost Studio-PC, whose Wi-Fi's way in is at 127.0.0.2 and its tailnet's at 127.0.0.1, its dial through Anywhere under way and never answered,",
    () {
      late StandingPhone phone;

      setUp(() async {
        final wifi = await fakeRuddr(
          port,
          address: InternetAddress('127.0.0.2'),
          secure: testPcSecurity(),
        );
        phone = await StandingPhone.start(
          MemoryTokens(
            'phone-token',
            PairedPc(
              addresses: const ['127.0.0.2', '127.0.0.1'],
              port: port,
              key: testPcKey,
              name: 'Studio-PC',
              endpointId: testServerId,
            ),
          ),
          anywhere: _unanswered,
        );
        await wifi.stop();
        await until(
          () async => await phone.dialsOfAnywhere() > 0,
          what: 'the phone to dial Anywhere',
        );
      });

      test(
        'when its Wi-Fi is back, where the PC answers, '
        'then it hears the PC again there within 5 s, not once its dial is out of time.',
        () async {
          await fakeRuddr(
            port,
            address: InternetAddress('127.0.0.2'),
            secure: testPcSecurity(),
          );
          final waiting = Stopwatch()..start();
          await phone.networkChanges();
          await phone.untilHeard(2);
          final took = waiting.elapsed;
          final stands = await phone.stands();

          expect(took, lessThan(_backWithin));
          expect(stands.host, '127.0.0.2');
        },
      );

      test(
        'when its tailnet is back, where the PC answers, '
        'then it hears the PC again there within 5 s, not once its dial is out of time.',
        () async {
          await fakeRuddr(port, secure: testPcSecurity());
          final waiting = Stopwatch()..start();
          await phone.networkChanges();
          await phone.untilHeard(2);
          final took = waiting.elapsed;
          final stands = await phone.stands();

          expect(took, lessThan(_backWithin));
          expect(stands.host, '127.0.0.1');
        },
      );
    },
  );

  group(
    "Given a phone at home that keeps Studio-PC and watches its machine on its Wi-Fi's way in, 127.0.0.2, the PC answering on its tailnet's, 127.0.0.1, too,",
    () {
      late StandingPhone phone;
      late int looks;

      setUp(() async {
        looks = 0;
        await fakeRuddr(
          port,
          build: 'wifi',
          address: InternetAddress('127.0.0.2'),
          secure: testPcSecurity(),
          takes: () async {
            looks++;
            return true;
          },
        );
        await fakeRuddr(
          port,
          build: 'tailnet',
          address: InternetAddress('127.0.0.1'),
          secure: testPcSecurity(),
        );
        phone = await StandingPhone.start(
          MemoryTokens(
            'phone-token',
            PairedPc(
              addresses: const ['127.0.0.2', '127.0.0.1'],
              port: port,
              key: testPcKey,
              name: 'Studio-PC',
              endpointId: testServerId,
            ),
          ),
        );
      });

      group(
        'when its Wi-Fi goes a moment and comes back, its watch never lost,',
        () {
          late int looksBefore;
          late PhoneStands stands;

          setUp(() async {
            looksBefore = looks;
            await phone.networkChanges();
            await phone.networkChanges();
            await _reaches('127.0.0.2', port);
            // The test's own connection.
            looks--;
            stands = await phone.stands();
          });

          test("then it stays on the Wi-Fi's, with the watch it had.", () {
            expect(
              (host: stands.host, openings: stands.openings),
              (host: '127.0.0.2', openings: 1),
            );
          });

          test('then it asks no way in, as none is nearer.', () {
            expect(looks - looksBefore, 0);
          });
        },
      );
    },
  );
}

/// A stand-in of Anywhere's way whose streams reach 127.0.0.1's [behind],
/// as a phone in an isolate of its own makes it there.
StandInAnywhere Function(TokenKeep keep) _through(int behind) =>
    (_) => StandInAnywhere(behind: behind);

/// A way through Anywhere whose dial is never answered.
StandInAnywhere _unanswered(TokenKeep keep) =>
    StandInAnywhere(behind: 1, answering: Completer<void>().future);

/// The rule (A566): within it of the network's return, the phone is through
/// to its PC or tries it anew.
const _backWithin = Duration(seconds: 5);

/// Reaches the server at [host] on [port] over a connection of its own, as
/// each ask of a phone's look does: an ask sent before it is there by then.
Future<void> _reaches(String host, int port) async {
  final client = HttpClient()..badCertificateCallback = (_, _, _) => true;
  try {
    await client
        .postUrl(Uri.https('$host:$port', '/reached'))
        .then((request) => request.close())
        .then((answer) => answer.drain<void>())
        .timeout(const Duration(seconds: 20));
  } finally {
    client.close(force: true);
  }
}

/// The time a slow PC or your way home takes, as the scenario says it.
Future<void> _after(Duration time) {
  final passed = Completer<void>();
  Timer(time, passed.complete);
  return passed.future;
}
