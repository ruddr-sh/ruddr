import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/seti.dart';

// Seti's map picks a file's mark as VS Code picks it (A276; review.md,
// *File icons*: "The set comes whole, with its own map"): by its whole
// name, else by its longest extension Seti names, else by its language as
// VS Code's built-in languages name it, else its plain mark; in lower case.

void main() {
  group("Given Seti's map, as VS Code ships it with its languages,", () {
    test('when the mark of lib/picker.dart is picked, '
        "then it is Dart's, by the language .dart names.", () {
      expect(setiIdOf('lib/picker.dart'), '_dart');
    });

    test('when the mark of pubspec.yaml is picked, '
        "then it is YAML's, by the language .yaml names.", () {
      expect(setiIdOf('pubspec.yaml'), '_yml');
    });

    test(
      'when the mark of protocol.spy.yaml is picked, '
      "then it is the plain one, its language being Serverpod's, which Seti names no mark for.",
      () {
        expect(setiIdOf('lib/src/protocol/protocol.spy.yaml'), '_default');
      },
    );

    test('when the mark of README.md is picked, '
        "then it is the one Seti gives that name, before Markdown's.", () {
      expect(setiIdOf('README.md'), '_info');
    });

    test('when the mark of picker.test.js is picked, '
        'then it is the one Seti gives test.js, before the one of .js.', () {
      expect(setiIdOf('lib/picker.test.js'), '_javascript_1');
    });

    test('when the mark of main.tf.json is picked, '
        "then it is the one Seti gives tf.json, before JSON's language's.", () {
      expect(setiIdOf('infra/main.tf.json'), '_terraform');
    });

    test(
      'when the mark of build.gradle.kts is picked, '
      "then it is Kotlin's, by an extension Seti names that no built-in language does.",
      () {
        expect(setiIdOf('android/app/build.gradle.kts'), '_kotlin');
      },
    );

    test('when the mark of Dockerfile is picked, '
        "then it is Docker's, by the language its whole name names.", () {
      expect(setiIdOf('Dockerfile'), '_docker');
    });

    test(
      'when the mark of compose.yaml is picked, '
      "then it is Docker Compose's, by its language's pattern, before YAML's.",
      () {
        expect(setiIdOf('deploy/compose.yaml'), '_docker_3');
      },
    );

    test("when the mark of a repository's .git/config is picked, "
        "then it is the config's, by a pattern on its path.", () {
      expect(setiIdOf('kestrel/.git/config'), '_config');
    });

    test('when the mark of LIB/PICKER.DART is picked, '
        "then it is Dart's, its name read in lower case.", () {
      expect(setiIdOf('LIB/PICKER.DART'), '_dart');
    });

    test(
      'when the mark of picker.orig is picked, '
      'then it is the plain one, no name, extension or language naming it.',
      () {
        expect(setiIdOf('lib/picker.orig'), '_default');
      },
    );
  });

  group("Given Serverpod's language, as its VS Code extension adds it,", () {
    test(
      'when the marks drawn for model.spy.yaml, model.spy.yml and model.spy are picked, '
      "then each is Serverpod's own, in place of Seti's plain one.",
      () {
        expect([
          languageMarkOf('lib/src/data/model.spy.yaml'),
          languageMarkOf('lib/src/data/model.spy.yml'),
          languageMarkOf('lib/src/data/model.spy'),
        ], List.filled(3, 'assets/marks/serverpod/serverpod.png'));
      },
    );

    test('when the mark drawn for pubspec.yaml is picked, '
        "then it is no language's own, Seti's YAML mark standing.", () {
      expect(languageMarkOf('pubspec.yaml'), isNull);
    });
  });
}
