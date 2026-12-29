import 'package:ruddr_server/src/tells_in_order.dart';
import 'package:test/test.dart';

// What the server tells at once, in order (S860): a listener that makes it
// tell again as it hears one, which a broadcast controller of `sync: true`
// throws at, has the next told after that one.

void main() {
  group(
    'Given two that listen, the first of which has 2 told as it hears 1, and 3 as it hears 2,',
    () {
      late TellsInOrder<int> tells;
      late List<String> heard;

      setUp(() {
        tells = TellsInOrder<int>();
        heard = [];
        tells.stream.listen((event) {
          heard.add('first $event');
          if (event < 3) tells.add(event + 1);
          heard.add('first done with $event');
        });
        tells.stream.listen((event) => heard.add('second $event'));
      });

      test(
        'when 1 is told, '
        'then both hear all three in order, each one through both before the next, and before what told 1 goes on.',
        () {
          tells.add(1);
          heard.add('told');

          expect(heard, [
            'first 1',
            'first done with 1',
            'second 1',
            'first 2',
            'first done with 2',
            'second 2',
            'first 3',
            'first done with 3',
            'second 3',
            'told',
          ]);
        },
      );
    },
  );

  test(
    'Given two that listen, the first of which has 2 told and closes it as it hears 1, '
    'when 1 is told, '
    'then the second hears 1, 2 and the end.',
    () async {
      final tells = TellsInOrder<int>();
      late Future<void> closed;
      tells.stream.listen((event) {
        if (event != 1) return;
        tells.add(2);
        closed = tells.close();
      });
      final heard = <String>[];
      tells.stream.listen(
        (event) => heard.add('$event'),
        onDone: () => heard.add('the end'),
      );

      tells.add(1);
      await closed;

      expect(heard, ['1', '2', 'the end']);
    },
  );

  test(
    'Given what tells in order, closed, '
    'when it is asked to tell one more, '
    'then it refuses, as a closed controller does.',
    () async {
      final tells = TellsInOrder<int>();
      await tells.close();

      expect(() => tells.add(1), throwsStateError);
    },
  );
}
