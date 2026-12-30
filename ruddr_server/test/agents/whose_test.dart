import 'package:ruddr_server/src/agents/whose.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show resumeNoteOf, typedNote;
import 'package:test/test.dart';

/// Whose a message typed into an agent is (S853), read of what the server keeps
/// of it: what its box keeps, what holds it back and who is told go by this.
void main() {
  const mail = '<hc from="t7 reviewer">Merge it.</hc>';

  test('Given words you sent, '
      'when it\'s asked whose they are, '
      'then they\'re yours.', () {
    final whose = Whose.of('Merge it.', caller: null, pulledBack: false);

    expect(whose, Whose.yours);
  });

  test('Given another agent\'s words, sent from its terminal t7, '
      'when it\'s asked whose they are, '
      'then they\'re an agent\'s.', () {
    final whose = Whose.of('Merge it.', caller: 't7', pulledBack: false);

    expect(whose, Whose.agents);
  });

  test('Given another agent\'s mail, whole as Up pulled it back, '
      'when it\'s asked whose it is, '
      'then it\'s an agent\'s still.', () {
    final whose = Whose.of(mail, caller: null, pulledBack: true);

    expect(whose, Whose.agents);
  });

  test('Given the lines of a page\'s notes, as Ruddr types them, '
      'when it\'s asked whose they are, '
      'then they\'re Ruddr\'s.', () {
    final whose = Whose.of(
      typedNote(['Main moved.']),
      caller: null,
      pulledBack: false,
    );

    expect(whose, Whose.ruddrs);
  });

  test(
    'Given Ruddr\'s own "Continue where you stopped.", as Up pulled it back, '
    'when it\'s asked whose it is, '
    'then it\'s Ruddr\'s still.',
    () {
      final whose = Whose.of(
        resumeNoteOf('Continue where you stopped.'),
        caller: null,
        pulledBack: true,
      );

      expect(whose, Whose.ruddrs);
    },
  );
}
