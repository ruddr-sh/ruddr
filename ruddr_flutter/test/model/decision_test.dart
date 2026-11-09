import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/project.dart';

/// A decision of Design pages' agent, on [topic], coded [code].
Decision decisionOn(String topic, {String code = 'p8'}) => Decision(
  id: const DecisionId(8),
  project: const ProjectId(3),
  topic: topic,
  code: code,
  chat: const ChatId(3),
  state: DecisionState.waiting,
  kind: DecisionKind.one,
  latestVersion: 1,
);

void main() {
  test('Given a decision on design-pages, '
      'when its header names its topic, '
      'then it reads Design pages.', () {
    expect(decisionOn('design-pages').topicLabel, 'Design pages');
  });

  test('Given a decision coded p17, '
      'when its header gives its code, '
      'then it reads P17.', () {
    expect(decisionOn('shell', code: 'p17').codeLabel, 'P17');
  });

  test('Given a decision on no topic, '
      'when its header names its topic, '
      'then it reads nothing.', () {
    expect(decisionOn('').topicLabel, '');
  });

  test('Given the capture name A.desktop.2560.light.png, '
      'when it is read, '
      'then it is option a on the desktop, 2560 wide, in the light theme.', () {
    final capture = Capture.of('A.desktop.2560.light.png')!;

    expect(
      (capture.option, capture.state, capture.width, capture.theme),
      ('a', 'desktop', 2560, 'light'),
    );
  });

  test('Given the capture name 12.results.420.dark.png, '
      'when it is read, '
      'then it is option 12.', () {
    expect(Capture.of('12.results.420.dark.png')?.option, '12');
  });

  test('Given a file named notes.png beside the captures, '
      'when it is read as a capture, '
      'then it is none.', () {
    expect(Capture.of('notes.png'), isNull);
  });

  test('Given a capture name whose width starts with 0, '
      'when it is read, '
      'then it is none.', () {
    expect(Capture.of('a.desktop.0420.light.png'), isNull);
  });

  test('Given a commit sha of 40 hex digits, '
      'when its row shortens it, '
      'then it keeps its first 7.', () {
    expect(
      const DecisionCommit('9c41e2a5d0b6f3e1a7c2d9b4e8f1a3c5d7e9b2f4').short,
      '9c41e2a',
    );
  });

  test('Given a commit sha of 7 hex digits, '
      'when its row shortens it, '
      'then it is kept whole.', () {
    expect(const DecisionCommit('9c41e2a').short, '9c41e2a');
  });

  test("Given P8 waiting for Design pages' agent, "
      "when Design pages' dot asks whether a decision waits on its agent, "
      'then one does.', () {
    expect(waitsIn({const ChatId(3)}, [decisionOn('shell')]), isTrue);
  });

  test("Given P8, Design pages' agent going on with A meanwhile, "
      "when Design pages' dot asks whether a decision waits on its agent, "
      'then none does.', () {
    final goesOn = decisionOn(
      'shell',
    ).copyWith(state: DecisionState.notBlocking, goesOnWith: 'A');

    expect(waitsIn({const ChatId(3)}, [goesOn]), isFalse);
  });

  test("Given P8 waiting for Design pages' agent, "
      "when another chat's dot asks whether a decision waits on its agent, "
      'then none does.', () {
    expect(waitsIn({const ChatId(4)}, [decisionOn('shell')]), isFalse);
  });
}
