/// The log of job [job], whose setup failed as GitHub wrote it of try 243's
/// (S694): Flutter's download failed in a step let to fail, then in the one
/// that fetches it again, whose failure ended the job; then its steps
/// skipped, and the job's clean-up ([cleanUp]).
String setupFailedLog(String job) => unknownStepLog(job, [
  '##[group]Run ./.github/actions/setup',
  '##[endgroup]',
  '##[start-action display=Run subosito/flutter-action@65e5822;id=__self.flutter]',
  '##[start-action display=Set action inputs;id=__self.flutter.flutter-action]',
  r'##[group]Run $GITHUB_ACTION_PATH/setup.sh -p \',
  '##[endgroup]',
  'curl: (7) Failed to connect the first time',
  '##[error]Process completed with exit code 7.',
  '##[end-action id=__self.flutter.flutter-action;outcome=failure;conclusion=failure;duration_ms=3128]',
  '##[end-action id=__self.flutter;outcome=failure;conclusion=success;duration_ms=3471]',
  '##[start-action display=Flutter fetched once more;id=__self.again]',
  '##[start-action display=Set action inputs;id=__self.again.flutter-action]',
  r'##[group]Run $GITHUB_ACTION_PATH/setup.sh -p \',
  '\x1B[36;1m  -n \'3.44.4\' \\\x1B[0m',
  '##[endgroup]',
  'curl: (7) Failed to connect the second time',
  '##[error]Process completed with exit code 7.',
  '##[end-action id=__self.again.flutter-action;outcome=failure;conclusion=failure;duration_ms=3128]',
  '##[start-action display=Cache Flutter;id=__self.again.cache-flutter]',
  '##[end-action id=__self.again.cache-flutter;outcome=skipped;conclusion=skipped;duration_ms=0]',
  '##[end-action id=__self.again;outcome=failure;conclusion=failure;duration_ms=3471]',
  '##[start-action display=The packages;id=__self.__run_3]',
  '##[end-action id=__self.__run_3;outcome=skipped;conclusion=skipped;duration_ms=0]',
  ...cleanUp,
]);

/// What GitHub writes after a job's last step, as it cleans it up: each of
/// its actions' own, which pass.
const cleanUp = [
  'Post job cleanup.',
  '##[start-action display=Flutter fetched once more;id=__39867923-6ac4.again]',
  'Post job cleanup.',
  '##[end-action id=__39867923-6ac4.again;outcome=success;conclusion=success;duration_ms=9]',
  '##[start-action display=Run subosito/flutter-action@65e5822;id=__39867923-6ac4.flutter]',
  'Post job cleanup.',
  '##[end-action id=__39867923-6ac4.flutter;outcome=success;conclusion=success;duration_ms=13]',
  'Post job cleanup.',
  'Cleaning up orphan processes',
];

/// [lines] as gh gives those of [job]'s log, when it can't tell its steps
/// apart: the whole job's, its setup's and its clean-up's among them.
String unknownStepLog(String job, List<String> lines) => [
  for (final line in lines)
    '$job\tUNKNOWN STEP\t2026-12-24T10:22:44.9156564Z $line',
].join('\n');
