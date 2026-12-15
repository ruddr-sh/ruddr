@Tags(['hc'])
library;

import 'dart:io';

import 'package:ruddr_server/src/machine/core_start.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/core_starts.dart';
import 'support/scratch_session.dart';
import '../support/sessions.dart';

/// The foot's "start it" (S232; startup.md): `machine.startCore` starts
/// hc's core when none answers, for the owner alone, and leaves one that
/// answers as it is. Each on a scratch session of its own, never your core.
void main() {
  withServerpod('Starting hc\'s core from the foot', (
    sessionBuilder,
    endpoints,
  ) {
    /// The start the server keeps, for [session], through [start].
    void startsIn(ScratchSession session, String start) {
      RuddrServices.core = CoreStart(
        script: start,
        hc: ScratchSession.hc,
        shell: '/bin/sh',
        environment: session.environment,
      );
      addTearDown(() => RuddrServices.core = null);
    }

    group(
      'Given hc\'s core silent for a scratch session, and the server\'s start of it told to start one without a unit of its own,',
      () {
        late ScratchSession session;

        setUpAll(() async {
          session = await ScratchSession.make();
          addTearDown(session.stop);
          final folder = await Directory.systemTemp.createTemp('s232.');
          addTearDown(() => folder.delete(recursive: true));
          startsIn(
            session,
            await startWithoutUnit('${folder.path}/start-core.sh'),
          );
        });

        group('when the app asks the server to start it,', () {
          late int? pid;

          setUpAll(() async {
            await endpoints.machine.startCore(asOwner(sessionBuilder));
            pid = await session.corePid();
          });

          test('then a core answers on the session\'s socket.', () {
            expect(pid, isNotNull);
          });
        });
      },
    );

    group(
      'Given hc\'s core answering for a scratch session, and the server\'s start of it told to start one without a unit of its own,',
      () {
        late ScratchSession session;
        late int first;

        setUpAll(() async {
          session = await ScratchSession.make();
          addTearDown(session.stop);
          first = await session.startCore();
          final folder = await Directory.systemTemp.createTemp('s232.');
          addTearDown(() => folder.delete(recursive: true));
          startsIn(
            session,
            await startWithoutUnit('${folder.path}/start-core.sh'),
          );
        });

        group('when the app asks the server to start it,', () {
          late int? now;

          setUpAll(() async {
            await endpoints.machine.startCore(asOwner(sessionBuilder));
            now = await session.corePid();
          });

          test('then the core is the one that answered: the same pid.', () {
            expect(now, first);
          });
        });
      },
    );
  });
}
