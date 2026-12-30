import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/timing/frame_times.dart';
import 'package:ruddr_server/src/timing/hour_files.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until, untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/disk_heard.dart';
import '../support/scratch_files.dart' show newScratch;
import '../support/sessions.dart';

/// What each paired device counts of its frames as you scroll, told by
/// `devices.scrolled` and kept a week on this PC (S965), and what a week of it
/// says by device and view.
void main() {
  withServerpod('What the devices tell of their frames', (builder, endpoints) {
    /// The frames kept in [folder] by the server's clock, [now], your pairings
    /// read once [reads] is done (mechanics only).
    FrameTimes framesIn(
      String folder, {
      required DateTime Function() now,
      Future<void>? reads,
    }) {
      final frames = RuddrServices.frameTimes = FrameTimes(
        folder: folder,
        withSession: <T>(action) async {
          await reads;
          return action(builder.build());
        },
        now: now,
      );
      addTearDown(() async {
        RuddrServices.frameTimes = null;
        await frames.close();
      });
      return frames;
    }

    /// What's kept in [folder], whenever it was told, once that's [count]
    /// stretches at least (mechanics only).
    Future<List<KeptStretch>> kept(String folder, {required int count}) async {
      var stretches = <KeptStretch>[];
      await until(() async {
        await RuddrServices.frameTimes.flush();
        stretches = await FrameTimes.read(folder, since: DateTime.utc(2026));
        return stretches.length >= count;
      }, what: '$count stretches kept');
      return stretches;
    }

    group(
      'Given your Pixel 9 paired as app 7 and your Windows PC as app 8, and nothing told of their frames, on 1 December at 09:59, UTC,',
      () {
        late String folder;
        late DateTime now;

        setUp(() async {
          folder = await newScratch('frame-times');
          now = DateTime.utc(2026, 12, 1, 9, 59);
          framesIn(folder, now: () => now);
          final session = builder.build();
          await _paired(
            session,
            app: 7,
            on: DevicePlatform.android,
            model: 'Pixel 9',
          );
          await _paired(session, app: 8, on: DevicePlatform.windows);
        });

        test(
          'when the phone tells of a chat scrolled and the PC of a page, '
          'then each is kept as its own device\'s, with what it counted.',
          () async {
            await endpoints.devices.scrolled(asOwner(builder, app: 7), [
              ScrollStretch(
                view: ScrolledView.chat,
                sheet: SheetOver.over,
                refreshRate: 120,
                frames: 210,
                late: 14,
                longestBuildMs: 9.1,
                longestRasterMs: 21.4,
                longestFrameMs: 33.25,
                took: const Duration(milliseconds: 1900),
              ),
            ], version: '1.1.0-49');
            await endpoints.devices.scrolled(asOwner(builder, app: 8), [
              ScrollStretch(
                view: ScrolledView.page,
                refreshRate: 60,
                frames: 55,
                late: 0,
                longestFrameMs: 17.1,
                took: const Duration(milliseconds: 920),
              ),
            ], version: '1.1.0');

            expect(
              [
                for (final each in await kept(folder, count: 2))
                  {
                    'at': each.at,
                    'device': each.device,
                    'model': each.model,
                    'system': each.system,
                    'version': each.version,
                    ...each.stretch.toJson()..remove('__className__'),
                  },
              ],
              [
                {
                  'at': DateTime.utc(2026, 12, 1, 9, 59),
                  'device': 7,
                  'model': 'Pixel 9',
                  'system': DevicePlatform.android,
                  'version': '1.1.0-49',
                  'view': 'chat',
                  'sheet': 'over',
                  'refreshRate': 120.0,
                  'frames': 210,
                  'late': 14,
                  'longestBuildMs': 9.1,
                  'longestRasterMs': 21.4,
                  'longestFrameMs': 33.25,
                  'took': 1900,
                },
                {
                  'at': DateTime.utc(2026, 12, 1, 9, 59),
                  'device': 8,
                  'model': null,
                  'system': DevicePlatform.windows,
                  'version': '1.1.0',
                  'view': 'page',
                  'refreshRate': 60.0,
                  'frames': 55,
                  'late': 0,
                  'longestFrameMs': 17.1,
                  'took': 920,
                },
              ],
            );
          },
        );

        test(
          'when a later app tells of a view and a sheet by names this server doesn\'t know, its call\'s JSON dispatched as the server dispatches one, '
          'then the stretch is kept, with neither name.',
          () async {
            final session = asOwner(builder, app: 7).build();
            final call = await session.serverpod.endpoints.getMethodCallContext(
              createSessionCallback: (_) => session,
              endpointPath: 'devices',
              methodName: 'scrolled',
              parameters: {
                'stretches': [
                  {
                    'view': 'harbor-plan',
                    'sheet': 'beside',
                    'refreshRate': 120.0,
                    'frames': 90,
                    'late': 3,
                    'took': 750,
                  },
                ],
              },
              serializationManager: Protocol(),
            );

            await call.method.call(session, call.arguments);

            expect(
              [
                for (final each in await kept(folder, count: 1))
                  (each.stretch.view, each.stretch.sheet, each.stretch.frames),
              ],
              [(ScrolledView.unknown, SheetOver.unknown, 90)],
            );
          },
        );

        test(
          'when the phone tells of six stretches, of which one drew no frame, one had more late than drawn, one took a day, one a build of a day, and one\'s screen never refreshed, '
          'then only the one that can be is kept.',
          () async {
            await endpoints.devices.scrolled(asOwner(builder, app: 7), [
              _stretch(ScrolledView.chat, frames: 0),
              _stretch(ScrolledView.thread, frames: 10, late: 11),
              _stretch(ScrolledView.files, took: const Duration(days: 1)),
              _stretch(ScrolledView.home, longestBuildMs: 86400000),
              _stretch(ScrolledView.state, refreshRate: 0),
              _stretch(ScrolledView.decision),
            ]);

            expect(
              [
                for (final each in await kept(folder, count: 1))
                  each.stretch.view,
              ],
              [ScrolledView.decision],
            );
          },
        );

        test(
          'when the phone tells of more stretches than a call may, '
          'then the first of them are kept, as many as it may.',
          () async {
            await endpoints.devices.scrolled(asOwner(builder, app: 7), [
              for (var at = 1; at <= FrameTimes.mostTold + 5; at++)
                _stretch(ScrolledView.chat, frames: at),
            ]);

            expect(
              [
                for (final each in await kept(
                  folder,
                  count: FrameTimes.mostTold,
                ))
                  each.stretch.frames,
              ],
              [for (var at = 1; at <= FrameTimes.mostTold; at++) at],
            );
          },
        );

        test(
          'when the phone tells of a chat scrolled, and words in its version\'s place, '
          'then the stretch is kept, with no version.',
          () async {
            await endpoints.devices.scrolled(asOwner(builder, app: 7), [
              _stretch(ScrolledView.chat),
            ], version: 'the harbor plan');

            expect(
              [
                for (final each in await kept(folder, count: 1))
                  (each.stretch.view, each.version),
              ],
              [(ScrolledView.chat, null)],
            );
          },
        );

        test(
          'when an agent tells of a chat scrolled, and then the phone of your home, '
          'then the agent is refused, and only what the phone told is kept.',
          () async {
            final refused = await endpoints.devices
                .scrolled(asAgent(builder), [_stretch(ScrolledView.chat)])
                .then<Object?>((_) => null, onError: (Object error) => error);

            await endpoints.devices.scrolled(asOwner(builder, app: 7), [
              _stretch(ScrolledView.home),
            ]);
            expect(
              [
                (refused as AgentException?)?.kind,
                for (final each in await kept(folder, count: 1))
                  each.stretch.view,
              ],
              [AgentErrorKind.unauthorized, ScrolledView.home],
            );
          },
        );

        test(
          'when the phone tells of a chat scrolled, then of a thread eight days later, '
          'then only the thread is kept.',
          () async {
            await endpoints.devices.scrolled(asOwner(builder, app: 7), [
              _stretch(ScrolledView.chat),
            ]);
            await kept(folder, count: 1);
            now = DateTime.utc(2026, 12, 9, 9, 59);
            await endpoints.devices.scrolled(asOwner(builder, app: 7), [
              _stretch(ScrolledView.thread),
            ]);

            await until(
              () async => (await FrameTimes.read(
                folder,
                since: DateTime.utc(2026, 12, 9),
              )).isNotEmpty,
              what: 'the thread kept',
            );
            expect(
              [
                for (final each in await kept(folder, count: 1))
                  each.stretch.view,
              ],
              [ScrolledView.thread],
            );
          },
        );

        test(
          'when this PC\'s disk is full and the phone tells of a chat scrolled, '
          'then the disk is tried.',
          () async {
            final tried = await diskTried();
            await Link(
              '$folder/${HourFiles.hourOf(now)}.jsonl',
            ).create('/dev/full');

            await endpoints.devices.scrolled(asOwner(builder, app: 7), [
              _stretch(ScrolledView.chat),
            ]);

            await expectLater(
              untilDone(tried.future, 'the disk tried'),
              completes,
            );
          },
          testOn: 'linux',
        );
      },
    );

    group(
      'Given your Pixel 9 paired as app 7, on a server whose database answers nothing yet,',
      () {
        late String folder;
        late Completer<void> database;

        setUp(() async {
          folder = await newScratch('frame-times');
          database = Completer<void>();
          framesIn(
            folder,
            now: () => DateTime.utc(2026, 12, 1, 9, 59),
            reads: database.future,
          );
          await _paired(
            builder.build(),
            app: 7,
            on: DevicePlatform.android,
            model: 'Pixel 9',
          );
        });

        test(
          'when the phone tells of a chat scrolled, and the database answers later, '
          'then the phone is answered before it, and the stretch is kept after.',
          () async {
            await untilDone(
              endpoints.devices.scrolled(asOwner(builder, app: 7), [
                _stretch(ScrolledView.chat),
              ]),
              'the phone\'s answer',
            );
            final answeredFirst = !database.isCompleted;
            database.complete();

            expect(
              [
                answeredFirst,
                for (final each in await kept(folder, count: 1))
                  each.stretch.view,
              ],
              [true, ScrolledView.chat],
            );
          },
        );

        test(
          'when the phone tells of a chat scrolled in more calls than may wait for it, and the database answers later, '
          'then the first of them are kept, as many as may wait, and one told after.',
          () async {
            for (var call = 1; call <= FrameTimes.mostWaiting + 3; call++) {
              await endpoints.devices.scrolled(asOwner(builder, app: 7), [
                _stretch(ScrolledView.chat, frames: call),
              ]);
            }
            database.complete();
            await kept(folder, count: FrameTimes.mostWaiting);
            await endpoints.devices.scrolled(asOwner(builder, app: 7), [
              _stretch(ScrolledView.chat, frames: 200),
            ]);

            expect(
              [
                for (final each in await kept(
                  folder,
                  count: FrameTimes.mostWaiting + 1,
                ))
                  each.stretch.frames,
              ],
              [
                for (var call = 1; call <= FrameTimes.mostWaiting; call++) call,
                200,
              ],
            );
          },
        );
      },
    );
  });

  group(
    'Given a week in which your Pixel 9 told of two chats scrolled, 30 of their 300 frames late, and of a list of files, 1 of its 100 late, and your Windows PC of a page, 2 of its 50 late,',
    () {
      late List<KeptStretch> week;

      setUp(() {
        final pixel = (device: 7, model: 'Pixel 9', on: DevicePlatform.android);
        final pc = (device: 8, model: null, on: DevicePlatform.windows);
        week = [
          _told(
            pixel,
            ScrolledView.files,
            frames: 100,
            late: 1,
            longestFrameMs: 12,
            longestBuildMs: 4,
            longestRasterMs: 5,
          ),
          _told(
            pc,
            ScrolledView.page,
            frames: 50,
            late: 2,
            longestFrameMs: 34,
          ),
          _told(
            pixel,
            ScrolledView.chat,
            frames: 100,
            late: 5,
            longestFrameMs: 20,
            longestBuildMs: 8,
            longestRasterMs: 11,
          ),
          _told(
            pixel,
            ScrolledView.chat,
            frames: 200,
            late: 25,
            longestFrameMs: 61,
            longestBuildMs: 40,
            longestRasterMs: 9,
          ),
        ];
      });

      test(
        'when it\'s read by device and view, '
        'then each view says its stretches, its frames and those late, and the middle and the slowest of its longest frames, builds and rasters, a device\'s slowest view first.',
        () {
          final views = framesBy(week);

          expect(views, [
            (
              device: 7,
              model: 'Pixel 9',
              system: DevicePlatform.android,
              view: ScrolledView.chat,
              sheet: null,
              stretches: 2,
              frames: 300,
              late: 30,
              frame: (count: 2, median: 20.0, p95: 61.0, slowest: 61.0),
              build: (count: 2, median: 8.0, p95: 40.0, slowest: 40.0),
              raster: (count: 2, median: 9.0, p95: 11.0, slowest: 11.0),
            ),
            (
              device: 7,
              model: 'Pixel 9',
              system: DevicePlatform.android,
              view: ScrolledView.files,
              sheet: null,
              stretches: 1,
              frames: 100,
              late: 1,
              frame: (count: 1, median: 12.0, p95: 12.0, slowest: 12.0),
              build: (count: 1, median: 4.0, p95: 4.0, slowest: 4.0),
              raster: (count: 1, median: 5.0, p95: 5.0, slowest: 5.0),
            ),
            (
              device: 8,
              model: null,
              system: DevicePlatform.windows,
              view: ScrolledView.page,
              sheet: null,
              stretches: 1,
              frames: 50,
              late: 2,
              frame: (count: 1, median: 34.0, p95: 34.0, slowest: 34.0),
              build: null,
              raster: null,
            ),
          ]);
        },
      );

      test(
        'when the Pixel 9 also told of a chat scrolled under a sheet, and it\'s read by device and view, '
        'then that one stands apart from the chats with none.',
        () {
          final views = framesBy([
            ...week,
            _told(
              (device: 7, model: 'Pixel 9', on: DevicePlatform.android),
              ScrolledView.chat,
              sheet: SheetOver.over,
              frames: 80,
              late: 40,
            ),
          ]);

          expect(
            [
              for (final each in views)
                (each.device, each.view, each.sheet, each.late, each.frames),
            ],
            [
              (7, ScrolledView.chat, SheetOver.over, 40, 80),
              (7, ScrolledView.chat, null, 30, 300),
              (7, ScrolledView.files, null, 1, 100),
              (8, ScrolledView.page, null, 2, 50),
            ],
          );
        },
      );
    },
  );
}

/// Pairs an app with this server as [app], on [on], a [model] if it told one,
/// as its pairing keeps it (mechanics only).
Future<void> _paired(
  Session session, {
  required int app,
  required DevicePlatform on,
  String? model,
}) => PairedDevice.db.insertRow(
  session,
  PairedDevice(
    id: app,
    tokenHash: 'the hash of app $app\'s',
    way: PairingWay.code,
    platform: on,
    pairedAt: DateTime.utc(2026, 12),
    model: model,
  ),
);

/// A stretch of [view] scrolled, as a device counts one that can be, but for
/// what's given (mechanics only).
ScrollStretch _stretch(
  ScrolledView view, {
  SheetOver? sheet,
  double refreshRate = 120,
  int frames = 100,
  int late = 0,
  double? longestFrameMs,
  double? longestBuildMs,
  double? longestRasterMs,
  Duration took = const Duration(seconds: 1),
}) => ScrollStretch(
  view: view,
  sheet: sheet,
  refreshRate: refreshRate,
  frames: frames,
  late: late,
  longestFrameMs: longestFrameMs,
  longestBuildMs: longestBuildMs,
  longestRasterMs: longestRasterMs,
  took: took,
);

/// The stretch [by] a device told of [view], as it's read back (mechanics
/// only).
KeptStretch _told(
  ({int device, String? model, DevicePlatform on}) by,
  ScrolledView view, {
  required int frames,
  required int late,
  SheetOver? sheet,
  double? longestFrameMs,
  double? longestBuildMs,
  double? longestRasterMs,
}) => (
  at: DateTime.utc(2026, 12, 1, 9, 59),
  device: by.device,
  model: by.model,
  system: by.on,
  version: null,
  stretch: _stretch(
    view,
    sheet: sheet,
    frames: frames,
    late: late,
    longestFrameMs: longestFrameMs,
    longestBuildMs: longestBuildMs,
    longestRasterMs: longestRasterMs,
  ),
);
