import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';

import '../support/calls.dart';

void main() {
  test('Given an untitled chat with a finished turn, '
      'when its call is written as a Windows notification, '
      'then its heading is New chat · Finished.', () {
    final call = Call(
      id: 44,
      item: CallsPage.cadernosFinished.item,
      at: CallsPage.at,
      avatarSeed: 'tide-44',
    );

    final xml = toastXml(call);

    expect(xml, contains('<text>New chat · Finished</text>'));
  });

  test("Given a call about your PC's disk with no chat, "
      'when the call is written as a Windows notification, '
      "then its heading is Your PC's disk.", () {
    final call = Call(
      id: 45,
      item: const CallItem(CallType.disk, null),
      at: CallsPage.at,
      avatarSeed: 'disk',
    );

    final xml = toastXml(call);

    expect(xml, contains('<text>Your PC&apos;s disk</text>'));
  });

  test(
    "Given Search's decision, called while the window is behind, "
    'when it is written as a Windows notification, '
    'then it reads its chat and kind over its title, with Open giving back its call and its item, and Windows\' own Dismiss.',
    () {
      final xml = toastXml(CallsPage.searchDecision);
      final at = CallsPage.at.toUtc().toIso8601String();

      expect(
        xml,
        '<toast launch="{&quot;call&quot;:&quot;42&quot;,&quot;type&quot;:&quot;decision&quot;,&quot;chatId&quot;:&quot;2&quot;,&quot;decisionId&quot;:&quot;20&quot;,&quot;at&quot;:&quot;$at&quot;}">'
        '<visual><binding template="ToastGeneric">'
        '<text>Search · Decision</text>'
        '<text>Search: empty state</text>'
        '</binding></visual>'
        '<actions>'
        '<action content="Open" arguments="{&quot;call&quot;:&quot;42&quot;,&quot;type&quot;:&quot;decision&quot;,&quot;chatId&quot;:&quot;2&quot;,&quot;decisionId&quot;:&quot;20&quot;,&quot;at&quot;:&quot;$at&quot;}" activationType="foreground"/>'
        '<action content="Dismiss" arguments="dismiss" activationType="system"/>'
        '</actions>'
        '</toast>',
      );
    },
  );

  test("Given Retry fix's Allow? on a command with XML's own characters, "
      'when it is written as a Windows notification, '
      'then its title reads as the command does.', () {
    final call = Call(
      id: 43,
      item: CallsPage.retryPush.item,
      at: CallsPage.at,
      chatName: 'Retry fix',
      avatarSeed: 'aa53',
      title: 'git log --format="%h <%an>" && echo \'done\'',
    );

    final xml = toastXml(call);

    expect(
      xml,
      contains(
        '<text>git log --format=&quot;%h &lt;%an&gt;&quot; &amp;&amp; echo &apos;done&apos;</text>',
      ),
    );
  });

  test("Given Cadernos's finished turn, with no title read, "
      'when it is written as a Windows notification, '
      'then it reads its chat and kind alone.', () {
    final call = Call(
      id: 44,
      item: CallsPage.cadernosFinished.item,
      at: CallsPage.at,
      chatName: 'Cadernos',
      avatarSeed: 'a2ta',
    );

    final xml = toastXml(call);

    expect(
      xml,
      contains(
        '<binding template="ToastGeneric"><text>Cadernos · Finished</text></binding>',
      ),
    );
  });

  group('Given a Windows notification of Search\'s decision,', () {
    test('when its Open gives back what it was written with, '
        'then the app has its call and its item.', () {
      final opened = openedOf(
        '{"call":"42","type":"decision","chatId":"2","decisionId":"20"}',
      );

      expect(opened, (call: 42, item: CallsPage.searchDecision.item));
    });

    test("when Windows gives back Dismiss's arguments, "
        'then the app has no call.', () {
      final opened = openedOf('dismiss');

      expect(opened, isNull);
    });

    test('when Windows gives back nothing, '
        'then the app has no call.', () {
      final opened = openedOf(null);

      expect(opened, isNull);
    });
  });
}
