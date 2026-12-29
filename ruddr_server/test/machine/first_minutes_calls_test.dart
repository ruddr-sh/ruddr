import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:ruddr_server/src/refusals.dart' show yourPc;
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../calls/support/pushes.dart' show pairedPhone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import 'support/stand_in_installs.dart';

/// The first minutes' calls are the computer's app's alone (S580;
/// startup.md, The first minutes): `machine.add`, `machine.signInAgent`
/// and `machine.cancelAgentSignIn` add to this machine and sign its agents
/// in, so a phone's app is refused, in words; an agent's process is
/// refused bare, as Serverpod refuses a call of the machine's class with
/// no token of your app's (S446; SPEC §20).
void main() {
  /// The refusal of a phone's call.
  final phones = 'programs are added, and agents signed in, on $yourPc itself';

  withServerpod('The first minutes\' calls', (builder, endpoints) {
    setUpAll(() async {
      RuddrServices.pairing = Pairing(
        withSession: <T>(action) => action(builder.build()),
      );
      addTearDown(() => RuddrServices.pairing = null);
    });

    group(
      'Given your phone paired as app 7, your computer\'s app as app 1, and a machine of its own with no Claude,',
      () {
        setUp(() async {
          // Each test's own, as the database goes back after each.
          await pairedPhone(builder.build(), id: 7);
        });

        setUpAll(() async {
          final world = await InstallWorld.make();
          RuddrServices.adds = world.adds(
            await world.machine(),
            list: await world.list({}),
          );
          addTearDown(() => RuddrServices.adds = null);
        });

        test(
          'when your phone adds Claude, then it\'s refused, saying that\'s for Ruddr on your computer.',
          () async {
            final refused = endpoints.machine.add(
              asOwner(builder, app: 7),
              'claude',
            );

            await expectLater(
              refused,
              throwsA(_refused(AgentErrorKind.unauthorized, phones)),
            );
          },
        );

        test(
          'when your phone signs Claude in, then it\'s refused, saying that\'s for Ruddr on your computer.',
          () async {
            final refused = endpoints.machine.signInAgent(
              asOwner(builder, app: 7),
              AgentKind.claude,
            );

            await expectLater(
              refused,
              throwsA(_refused(AgentErrorKind.unauthorized, phones)),
            );
          },
        );

        test(
          'when your phone cancels an agent\'s sign-in, then it\'s refused, saying that\'s for Ruddr on your computer.',
          () async {
            final refused = endpoints.machine.cancelAgentSignIn(
              asOwner(builder, app: 7),
            );

            await expectLater(
              refused,
              throwsA(_refused(AgentErrorKind.unauthorized, phones)),
            );
          },
        );

        test(
          'when your computer\'s app adds git, then its call reaches what adds, which refuses git as neither hc nor an agent\'s own program.',
          () async {
            final refused = endpoints.machine.add(
              asOwner(builder, app: 1),
              'git',
            );

            await expectLater(
              refused,
              throwsA(
                _refused(
                  AgentErrorKind.invalid,
                  'Ruddr adds hc and the agents\' own programs alone, and '
                  'git is neither',
                ),
              ),
            );
          },
        );
      },
    );

    group('Given an agent\'s process, with its own token,', () {
      test(
        'when it adds Claude, then it\'s refused bare, as the machine\'s class takes your app\'s token (S446).',
        () async {
          final refused = endpoints.machine.add(asAgent(builder), 'claude');

          await expectLater(
            refused,
            throwsA(isA<ServerpodInsufficientAccessException>()),
          );
        },
      );

      test(
        'when it signs Claude in, then it\'s refused bare, as the machine\'s class takes your app\'s token (S446).',
        () async {
          final refused = endpoints.machine.signInAgent(
            asAgent(builder),
            AgentKind.claude,
          );

          await expectLater(
            refused,
            throwsA(isA<ServerpodInsufficientAccessException>()),
          );
        },
      );

      test(
        'when it cancels an agent\'s sign-in, then it\'s refused bare, as the machine\'s class takes your app\'s token (S446).',
        () async {
          final refused = endpoints.machine.cancelAgentSignIn(
            asAgent(builder),
          );

          await expectLater(
            refused,
            throwsA(isA<ServerpodInsufficientAccessException>()),
          );
        },
      );
    });
  });
}

/// An [AgentException] of [kind], with [message].
Matcher _refused(AgentErrorKind kind, String message) => isA<AgentException>()
    .having((error) => error.kind, 'kind', kind)
    .having((error) => error.message, 'message', message);
