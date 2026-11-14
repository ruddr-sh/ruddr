import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// The style your lists of pages take, kept as yours (S93; pages.md, One
/// style everywhere): the desktop's and the phone's apart, through a
/// restart.
void main() {
  withServerpod('Your pages\' style', (sessionBuilder, _) {
    group('Given no style chosen on either,', () {
      late DecisionWorld world;

      setUpAll(() async {
        world = await DecisionWorld.start(sessionBuilder);
        await PagesStyleChoice.db.deleteWhere(
          sessionBuilder.build(),
          where: (t) => t.id.notEquals(null),
        );
      });

      test(
        'when the desktop asks for its style, '
        'then it is a list.',
        () async {
          expect(await world.pages.style(phone: false), PagesStyle.list);
        },
      );
    });

    group('Given no style chosen on the desktop,', () {
      late DecisionWorld world;

      setUpAll(() async {
        world = await DecisionWorld.start(sessionBuilder);
        await PagesStyleChoice.db.deleteWhere(
          sessionBuilder.build(),
          where: (t) => t.id.notEquals(null),
        );
      });

      group(
        'when it chooses pictures and then a gallery at once, as its button pressed twice does,',
        () {
          late List<Object> failures;
          late PagesStyle kept;

          setUpAll(() async {
            failures = [];
            await Future.wait([
              world.pages
                  .setStyle(phone: false, style: PagesStyle.pictures)
                  .catchError(failures.add),
              world.pages
                  .setStyle(phone: false, style: PagesStyle.gallery)
                  .catchError(failures.add),
            ]);
            kept = await world.pages.style(phone: false);
          });

          test('then neither choice fails.', () {
            expect(failures, isEmpty);
          });

          test('then the gallery, chosen last, is kept.', () {
            expect(kept, PagesStyle.gallery);
          });
        },
      );
    });

    group(
      'Given the desktop\'s lists of pages left as a gallery, after pictures, and the phone\'s as pictures,',
      () {
        late DecisionWorld world;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          await world.pages.setStyle(phone: false, style: PagesStyle.pictures);
          await world.pages.setStyle(phone: false, style: PagesStyle.gallery);
          await world.pages.setStyle(phone: true, style: PagesStyle.pictures);
        });

        group('when the server starts again,', () {
          late PagesStyle desktop;
          late PagesStyle phone;

          setUpAll(() async {
            await world.restart();
            desktop = await world.pages.style(phone: false);
            phone = await world.pages.style(phone: true);
          });

          test('then the desktop\'s lists are a gallery.', () {
            expect(desktop, PagesStyle.gallery);
          });

          test('then the phone\'s are pictures.', () {
            expect(phone, PagesStyle.pictures);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
