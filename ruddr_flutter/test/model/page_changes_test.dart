import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/word_edits.dart' show diffOf;
import 'package:ruddr_flutter/src/model/page_changes.dart';

import '../support/page_fixtures.dart';

void main() {
  test(
    'Given the page as rendered in v1 and v2, '
    'when what changed is read, '
    'then the rewritten rule, the rule that came and the row its script added are outlined.',
    () {
      final changes = changesOf(PagesPage.v1Rendered, PagesPage.v2Rendered);

      expect(changes?.outline, [
        'html>body:2>main:1>section:2>ol:2>li:3',
        'html>body:2>main:1>section:2>ol:2>li:4',
        'html>body:2>main:1>section:3>ul:2>li:4',
      ]);
    },
  );

  test('Given a version rendered alike, '
      'when what changed is read, '
      'then nothing is.', () {
    final changes = changesOf(PagesPage.v1Rendered, PagesPage.v1Rendered);

    expect(changes, PageChanges.none);
  });

  test('Given rows alike, and a row added among them, '
      'when what changed is read, '
      'then only the row added is outlined, not the rows after it.', () {
    final older = renderedOf(const [
      (0, 'html', ''),
      (1, 'ul', ''),
      (2, 'li', 'Row'),
      (2, 'li', 'Row'),
    ]);
    final newer = renderedOf(const [
      (0, 'html', ''),
      (1, 'ul', ''),
      (2, 'li', 'Row'),
      (2, 'li', 'New'),
      (2, 'li', 'Row'),
    ]);

    final changes = changesOf(older, newer);

    expect(changes?.outline, ['html>ul:1>li:2']);
  });

  test('Given a list that came whole, its rows in it, '
      'when what changed is read, '
      'then the list alone is outlined.', () {
    final older = renderedOf(const [(0, 'html', ''), (1, 'p', 'Text')]);
    final newer = renderedOf(const [
      (0, 'html', ''),
      (1, 'p', 'Text'),
      (1, 'ul', ''),
      (2, 'li', 'One'),
      (2, 'li', 'Two'),
    ]);

    final changes = changesOf(older, newer);

    expect(changes?.outline, ['html>ul:2']);
  });

  test('Given a rule rewritten, and its emphasis in it rewritten too, '
      'when what changed is read, '
      'then the rule alone is outlined.', () {
    final older = renderedOf(const [
      (0, 'html', ''),
      (1, 'li', 'Try it opens in the App tab'),
      (2, 'em', 'the App tab'),
    ]);
    final newer = renderedOf(const [
      (0, 'html', ''),
      (1, 'li', 'Try it opens over the window'),
      (2, 'em', 'over the window'),
    ]);

    final changes = changesOf(older, newer);

    expect(changes?.outline, ['html>li:1']);
  });

  test('Given a rule rewritten, and a note that came in it, '
      'when what changed is read, '
      'then the rule alone is outlined.', () {
    final older = renderedOf(const [
      (0, 'html', ''),
      (1, 'li', 'Try it opens in the App tab'),
    ]);
    final newer = renderedOf(const [
      (0, 'html', ''),
      (1, 'li', 'Try it opens over the window'),
      (2, 'small', 'P9'),
    ]);

    final changes = changesOf(older, newer);

    expect(changes?.outline, ['html>li:1']);
  });

  test(
    'Given a drawing whose list of states changed, and a rule in it rewritten, '
    'when what changed is read, '
    'then the rule alone is outlined.',
    () {
      final older = renderedOf(
        const [
          (0, 'html', ''),
          (1, 'section', ''),
          (2, 'li', 'Try it opens in the App tab'),
        ],
        attributes: const {'html>section:1': 'data-states=d-rest d-hover'},
      );
      final newer = renderedOf(
        const [
          (0, 'html', ''),
          (1, 'section', ''),
          (2, 'li', 'Try it opens over the window'),
        ],
        attributes: const {
          'html>section:1': 'data-states=d-rest d-hover d-new',
        },
      );

      final changes = changesOf(older, newer);

      expect(changes?.outline, ['html>section:1>li:1']);
    },
  );

  test('Given a drawing whose list of states changed, and nothing in it, '
      'when what changed is read, '
      'then the drawing is outlined.', () {
    final older = renderedOf(
      const [
        (0, 'html', ''),
        (1, 'section', ''),
        (2, 'li', 'Try it opens in the App tab'),
      ],
      attributes: const {'html>section:1': 'data-states=d-rest d-hover'},
    );
    final newer = renderedOf(
      const [
        (0, 'html', ''),
        (1, 'section', ''),
        (2, 'li', 'Try it opens in the App tab'),
      ],
      attributes: const {'html>section:1': 'data-states=d-rest d-hover d-new'},
    );

    final changes = changesOf(older, newer);

    expect(changes?.outline, ['html>section:1']);
  });

  test('Given a script that came, '
      'when what changed is read, '
      'then it is left out.', () {
    final older = renderedOf(const [(0, 'html', ''), (1, 'p', 'Text')]);
    final newer = renderedOf(const [
      (0, 'html', ''),
      (1, 'p', 'Text'),
      (1, 'script', ''),
    ]);

    final changes = changesOf(older, newer);

    expect(changes, PageChanges.none);
  });

  test('Given two versions that differ in more elements than it compares, '
      'when what changed is read, '
      'then it gives up.', () {
    final changes = changesOf(
      PagesPage.v1Rendered,
      PagesPage.v2Rendered,
      maxEdits: 2,
    );

    expect(changes, isNull);
  });

  test('Given two lists, the second with one item gone and one come, '
      'when their difference is read, '
      'then it names the gone item and the come one by their places.', () {
    final diff = diffOf(['a', 'b', 'c'], ['a', 'c', 'd']);

    expect(diff?.deleted, [1]);
    expect(diff?.inserted, [2]);
  });
}
