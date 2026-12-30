import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';
import '../support/sessions.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// A check: something for you to do.
const closeRuddr =
    '# Close Ruddr on Windows\n'
    'The new build goes in the moment it closes.';

/// How long a decision's stream may take to tell what was written.
const whileFollowed = Duration(seconds: 30);

/// The width and height [sizes] tell of each capture, by its name.
Map<String, (int, int)> sizesIn(List<CaptureSize>? sizes) => {
  for (final CaptureSize(:name, :width, :height) in sizes!)
    name: (width, height),
};

/// `ruddr decision capture` (decisions.md, Captures): PNGs copied into the
/// decision, one per `<option>.<state>.<width>.<theme>.png`, a new one
/// replacing the old, so every version shows today's; and the app's
/// `decisions.capture`, their bytes; and how large each one is, told with its
/// name (A654).
void main() {
  withServerpod(
    'A decision\'s captures',
    (sessionBuilder, endpoints) {
      /// Opens [markdown] for [caller] in [topic], waited for.
      Future<void> openIn(
        DecisionWorld world,
        Teammate caller,
        String topic,
        String markdown, {
        DecisionKind kind = DecisionKind.one,
      }) => world.decisions.open(
        caller.token,
        topic: topic,
        kind: kind,
        waits: true,
        markdown: markdown,
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", with options A and B,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
          });

          group(
            'when its coordinator captures a.desktop.2560.light.png, a.desktop.2560.dark.png, b.desktop.2560.light.png and b.phone.412.light.png,',
            () {
              late String line;
              late List<String> held;
              late DecisionVersion version;
              late List<int> bytes;

              setUpAll(() async {
                line = await world.decisions.addCaptures(
                  coordinator.token,
                  'shell/p1',
                  [
                    await pngNamed('a.desktop.2560.light.png', body: 'a light'),
                    await pngNamed('a.desktop.2560.dark.png', body: 'a dark'),
                    await pngNamed('b.desktop.2560.light.png', body: 'b light'),
                    await pngNamed('b.phone.412.light.png', body: 'b phone'),
                  ],
                );
                held = world.capturesIn(coordinator, 'shell', 'p1');
                final row = (await world.rowsOf(coordinator)).single;
                version = (await untilDone(
                  endpoints.decisions
                      .get(asOwner(sessionBuilder), row.id!, null)
                      .first,
                  'the read of shell/p1',
                )).version!;
                bytes = (await endpoints.decisions.capture(
                  asOwner(sessionBuilder),
                  row.id!,
                  'b.phone.412.light.png',
                )).buffer.asUint8List();
              });

              test(
                'then it prints the four, then that B has none at desktop · 2560 · dark and A none at phone · 412 · light.',
                () {
                  expect(
                    line,
                    '4 captures: a, b × desktop, phone × 2560, 412 × light, dark · '
                    'b has none at desktop · 2560 · dark; '
                    'a has none at phone · 412 · light',
                  );
                },
              );

              test('then the decision\'s captures folder holds the four.', () {
                expect(held, [
                  'a.desktop.2560.dark.png',
                  'a.desktop.2560.light.png',
                  'b.desktop.2560.light.png',
                  'b.phone.412.light.png',
                ]);
              });

              test('then the app gets the four names with v1.', () {
                expect(version.captures, [
                  'a.desktop.2560.dark.png',
                  'a.desktop.2560.light.png',
                  'b.desktop.2560.light.png',
                  'b.phone.412.light.png',
                ]);
              });

              test('then the app gets b.phone.412.light.png\'s bytes.', () {
                expect(bytes, pngBytes('b phone'));
              });
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", with a.phone.412.light.png captured, 390 by 988 pixels,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int id;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.addCaptures(coordinator.token, 'shell/p1', [
              await pngSized('a.phone.412.light.png', width: 390, height: 988),
            ]);
            id = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when the app gets shell/p1, '
            'then its size comes with v1.',
            () async {
              final version =
                  (await world.decisions.get(id).first.timeout(whileFollowed))
                      .version!;

              expect(sizesIn(version.captureSizes), {
                'a.phone.412.light.png': (390, 988),
              });
            },
          );

          test(
            'when the server starts again and the app gets shell/p1, '
            'then its size comes with v1.',
            () async {
              await world.restart();
              final version =
                  (await world.decisions.get(id).first.timeout(whileFollowed))
                      .version!;

              expect(sizesIn(version.captureSizes), {
                'a.phone.412.light.png': (390, 988),
              });
            },
          );

          test(
            'when its coordinator captures it again, 1080 by 675 pixels, as the app follows shell/p1, '
            'then the app is told its new size with its name.',
            () async {
              final told = StreamIterator(world.decisions.get(id));
              addTearDown(told.cancel);
              await told.moveNext().timeout(whileFollowed);

              await world.decisions.addCaptures(coordinator.token, 'shell/p1', [
                await pngSized(
                  'a.phone.412.light.png',
                  width: 1080,
                  height: 675,
                ),
              ]);
              await told.moveNext().timeout(whileFollowed);

              expect(told.current.captures, ['a.phone.412.light.png']);
              expect(sizesIn(told.current.captureSizes), {
                'a.phone.412.light.png': (1080, 675),
              });
            },
          );

          test(
            'when its coordinator captures b.phone.412.light.png, cut short in its header, '
            "then the app gets both names, and a's size alone.",
            () async {
              await world.decisions.addCaptures(coordinator.token, 'shell/p1', [
                await pngNamed('b.phone.412.light.png'),
              ]);
              final version =
                  (await world.decisions.get(id).first.timeout(whileFollowed))
                      .version!;

              expect(version.captures, [
                'a.phone.412.light.png',
                'b.phone.412.light.png',
              ]);
              expect(sizesIn(version.captureSizes), {
                'a.phone.412.light.png': (390, 988),
              });
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", with a.desktop.2560.light.png captured as "first",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.addCaptures(coordinator.token, 'shell/p1', [
              await pngNamed('a.desktop.2560.light.png', body: 'first'),
            ]);
          });

          group(
            'when its coordinator captures a.desktop.2560.light.png again, as "second",',
            () {
              late String line;
              late List<int> held;

              setUpAll(() async {
                line = await world.decisions.addCaptures(
                  coordinator.token,
                  'shell/p1',
                  [await pngNamed('a.desktop.2560.light.png', body: 'second')],
                );
                held = await File(
                  '${world.folderOf(coordinator, 'shell', 'p1')}/captures/'
                  'a.desktop.2560.light.png',
                ).readAsBytes();
              });

              test(
                'then it prints "1 capture replaced on a", then that B has none at desktop · 2560 · light.',
                () {
                  expect(
                    line,
                    '1 capture replaced on a · '
                    'b has none at desktop · 2560 · light',
                  );
                },
              );

              test('then the decision holds "second" under that name.', () {
                expect(held, pngBytes('second'));
              });
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", with a.desktop.2560.light.png captured as "first",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.addCaptures(coordinator.token, 'shell/p1', [
              await pngNamed('a.desktop.2560.light.png', body: 'first'),
            ]);
          });

          test(
            'when its coordinator captures a.desktop.2560.light.png again and b.desktop.2560.light.png, '
            'then it prints the new one and the one replaced.',
            () async {
              final line = await world.decisions.addCaptures(
                coordinator.token,
                'shell/p1',
                [
                  await pngNamed('a.desktop.2560.light.png', body: 'second'),
                  await pngNamed('b.desktop.2560.light.png'),
                ],
              );

              expect(
                line,
                '1 capture: b × desktop × 2560 × light · 1 replaced on a',
              );
            },
          );

          test(
            'when its coordinator captures A.desktop.2560.light.png, its option in capitals, '
            'then it replaces a.desktop.2560.light.png.',
            () async {
              await world.decisions.addCaptures(coordinator.token, 'shell/p1', [
                await pngNamed('A.desktop.2560.light.png', body: 'second'),
              ]);

              expect(world.capturesIn(coordinator, 'shell', 'p1'), [
                'a.desktop.2560.light.png',
              ]);
              expect(
                await File(
                  '${world.folderOf(coordinator, 'shell', 'p1')}/captures/'
                  'a.desktop.2560.light.png',
                ).readAsBytes(),
                pngBytes('second'),
              );
            },
          );

          test(
            'when its coordinator patches block A, and the app gets v1, '
            'then v1 shows today\'s capture.',
            () async {
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'A',
                '## A. Docked, with Expand {rec}',
              );
              final row = (await world.rowsOf(coordinator)).single;

              final first =
                  (await world.decisions.get(row.id!, version: 1).first)
                      .version!;

              expect(first.captures, ['a.desktop.2560.light.png']);
            },
          );

          test(
            'when the app asks for shell/p1\'s capture "../v1.md", '
            'then it is refused as not found.',
            () async {
              final row = (await world.rowsOf(coordinator)).single;

              final refusal = await failureOf(
                () => endpoints.decisions.capture(
                  asOwner(sessionBuilder),
                  row.id!,
                  '../v1.md',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.notFound,
                  'shell/p1 has no capture ../v1.md',
                ),
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", with options A and B,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
          });

          test(
            'when its coordinator captures a.heada.412.light.png and b.headb.412.light.png, each at its own state, '
            'then it prints the two, then that B has none at heada and A none at headb.',
            () async {
              final line = await world.decisions.addCaptures(
                coordinator.token,
                'shell/p1',
                [
                  await pngNamed('a.heada.412.light.png'),
                  await pngNamed('b.headb.412.light.png'),
                ],
              );

              expect(
                line,
                '2 captures: a, b × heada, headb × 412 × light · '
                'b has none at heada · 412 · light; '
                'a has none at headb · 412 · light',
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", with options A and B, and the check round2/c1 "Close Ruddr on Windows",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await openIn(
              world,
              coordinator,
              'round2',
              closeRuddr,
              kind: DecisionKind.check,
            );
          });

          test(
            'when its coordinator captures shot.png, '
            'then it is refused as invalid: a capture is named <option>.<state>.<width>.<theme>.png.',
            () async {
              final refusal = await failureOf(
                () async => world.decisions.addCaptures(
                  coordinator.token,
                  'shell/p1',
                  [await pngNamed('shot.png')],
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  '"shot.png" is no capture\'s name: one is '
                  '<option>.<state>.<width>.<theme>.png',
                ),
              );
            },
          );

          test(
            'when its coordinator captures c.desktop.2560.light.png, '
            'then it is refused as invalid: shell/p1 has no option C.',
            () async {
              final refusal = await failureOf(
                () async => world.decisions.addCaptures(
                  coordinator.token,
                  'shell/p1',
                  [await pngNamed('c.desktop.2560.light.png')],
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  '"c.desktop.2560.light.png" is of no option of shell/p1',
                ),
              );
            },
          );

          test(
            'when its coordinator captures a.desktop.2560.light.png that is text, '
            'then it is refused as invalid: it is no PNG.',
            () async {
              final folder = await Directory.systemTemp.createTemp('text.');
              addTearDown(() => folder.delete(recursive: true));
              final path = '${folder.path}/a.desktop.2560.light.png';
              await File(path).writeAsString('Not a picture');

              final refusal = await failureOf(
                () => world.decisions.addCaptures(
                  coordinator.token,
                  'shell/p1',
                  [path],
                ),
              );

              expect(
                refusal,
                agentError(AgentErrorKind.invalid, '$path is no PNG'),
              );
            },
          );

          test(
            'when its coordinator captures the relative path out/a.desktop.2560.light.png, '
            'then it is refused as invalid: the path is no absolute one.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.addCaptures(
                  coordinator.token,
                  'shell/p1',
                  ['out/a.desktop.2560.light.png'],
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'out/a.desktop.2560.light.png is no absolute path',
                ),
              );
            },
          );

          test(
            'when its coordinator captures a.desktop.2560.light.png and c.desktop.2560.light.png together, '
            'then neither is copied in.',
            () async {
              await failureOf(
                () async => world.decisions.addCaptures(
                  coordinator.token,
                  'shell/p1',
                  [
                    await pngNamed('a.desktop.2560.light.png'),
                    await pngNamed('c.desktop.2560.light.png'),
                  ],
                ),
              );

              expect(world.capturesIn(coordinator, 'shell', 'p1'), isEmpty);
            },
          );

          test(
            'when its coordinator captures a.desktop.2560.light.png for the check round2/c1, '
            'then it is refused as invalid: a check has no options.',
            () async {
              final refusal = await failureOf(
                () async => world.decisions.addCaptures(
                  coordinator.token,
                  'round2/c1',
                  [await pngNamed('a.desktop.2560.light.png')],
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'a check has no options to capture',
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
