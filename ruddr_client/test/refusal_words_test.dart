import 'package:ruddr_client/refusal_words.dart';
import 'package:test/test.dart';

/// A refusal's one text, written for an agent, as a person reads it (S839).
void main() {
  test("Given 'this chat runs on nothing', "
      "when it's said as a sentence, "
      'then it has its capital and its full stop.', () {
    final said = sentenceOf('this chat runs on nothing');

    expect(said, 'This chat runs on nothing.');
  });

  test("Given 'hc is not running', which begins with a program's name, "
      "when it's said as a sentence, "
      'then the name stays as it is written.', () {
    final said = sentenceOf('hc is not running');

    expect(said, 'hc is not running.');
  });

  test("Given 'shell/p8 is settled', which begins with a decision's name, "
      "when it's said as a sentence, "
      'then the name stays as it is written.', () {
    final said = sentenceOf('shell/p8 is settled');

    expect(said, 'shell/p8 is settled.');
  });

  test('Given words that are sentences already, the last ending in a quote, '
      "when they're said as a sentence, "
      'then they stay as they are.', () {
    final said = sentenceOf('Nothing changed. It says "Try again."');

    expect(said, 'Nothing changed. It says "Try again."');
  });
}
