import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:test/test.dart';

/// A land's guard words as its project's checkout runs them (L481): the
/// command after their settings, a path from the repository's top, made
/// that path in the checkout; every other word as written.
void main() {
  group('Given the project checkout /work/app,', () {
    test(
      'when guard words that set the guard\'s settings, then name .agents/skills/qa/scripts/guarded-test.sh, are run from it, '
      'then the settings stay as written and the guard is the checkout\'s.',
      () {
        expect(
          guardFrom(
            'GUARD_PROFILE=suite GUARD_TMP_ROOT=/tmp/ruddr-guard '
                '.agents/skills/qa/scripts/guarded-test.sh',
            '/work/app',
          ),
          'GUARD_PROFILE=suite GUARD_TMP_ROOT=/tmp/ruddr-guard '
          '\'/work/app/.agents/skills/qa/scripts/guarded-test.sh\'',
        );
      },
    );

    test(
      'when guard words that name their guard by its absolute path are run from it, '
      'then they stay as written.',
      () {
        expect(
          guardFrom('GUARD_PROFILE=small /opt/guard.sh', '/work/app'),
          'GUARD_PROFILE=small /opt/guard.sh',
        );
      },
    );

    test(
      'when guard words that run a command on the PATH, sh, are run from it, '
      'then they stay as written.',
      () {
        expect(guardFrom('sh tool/guard.sh', '/work/app'), 'sh tool/guard.sh');
      },
    );
  });
}
