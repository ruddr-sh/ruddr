import 'package:clock/clock.dart';
import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/model/thread.dart';
import 'package:command_flutter/src/shell/chat_avatar.dart';
import 'package:command_flutter/src/shell/chat_list.dart';
import 'package:command_flutter/src/shell/composer.dart';
import 'package:command_flutter/src/shell/info_run.dart';
import 'package:command_flutter/src/shell/needs_you.dart';
import 'package:command_flutter/src/shell/thread_view.dart';
import 'package:command_flutter/src/theme/palette.dart';
import 'package:command_flutter/src/theme/sizes.dart';
import 'package:command_flutter/src/theme/tokens.dart';
import 'package:command_flutter/src/widgets/line_box.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// The phone's sizes, which the shared widgets take on the phone. Their
/// values are app.css's, which the captures show: these tests pin none.
const phone = Sizes.phone;

/// Finds the chat row whose first line reads [line].
Finder rowOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(ChatRow));

/// What you asked Search first, as its thread starts.
const asked = 'Next: the empty state for Search. This is how it looks today.';

/// Finds [text] in the open chat's thread.
Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

/// The ground of the bubble that holds [text].
Finder bubbleOf(String text) => find
    .descendant(
      of: find.ancestor(of: inThread(text), matching: find.byType(BubbleView)),
      matching: find.byType(DecoratedBox),
    )
    .first;

/// The ground of the card in the open chat's thread.
final cardGround = find.descendant(
  of: find.byType(ThreadView),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).borderRadius ==
            BorderRadius.circular(Radii.float),
  ),
);

/// The type size of the first word [text] draws.
double sizeOf(WidgetTester tester, Finder text) {
  final paragraph = tester.renderObject<RenderParagraph>(text);
  TextStyle? style;
  InlineSpan span = paragraph.text;
  while (true) {
    style = style?.merge(span.style) ?? span.style;
    if (span is! TextSpan || (span.text?.isNotEmpty ?? false)) break;
    final children = span.children;
    if (children == null || children.isEmpty) break;
    span = children.first;
  }
  return style!.fontSize!;
}

/// A backend that ends each chat's stream as it starts, as the server does
/// for a chat it doesn't have.
class EndingStreams extends FakeBackend {
  EndingStreams({super.chats, super.threads});

  @override
  Stream<ThreadChange> watchThread(ChatId chat) =>
      Stream.value(const ThreadChange(ended: 'The server has no such chat'));
}

/// Starts the phone's list on the page's chats, at rest.
Future<void> pumpList(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpFrame(
    tester,
    const PhoneList(),
    backend: FakeBackend(chats: ChatState.atRest),
  );
  await tester.pump(motionLimit);
}

/// Starts Search's chat on the phone, with its thread as the page draws it.
Future<void> pumpSearch(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpFrame(
    tester,
    PhoneChat(chat: ChatState.search.id),
    backend: FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    ),
  );
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  group('Given the phone\'s list,', () {
    testWidgets(
      'when it shows, '
      'then a chat row holds the phone\'s avatar inside the phone\'s row padding, with its name the phone\'s row spacing after it.',
      (tester) async {
        await pumpList(tester);

        final row = rowOf('Search · Larch');
        final avatar = tester.getRect(
          find.descendant(of: row, matching: find.byType(ChatAvatar)),
        );
        final name = tester.getRect(find.text('Search · Larch'));
        expect(avatar.size, Size.square(phone.avatar));
        expect(avatar.left - tester.getRect(row).left, phone.rowPadding.left);
        expect(name.left - avatar.right, phone.rowSpacing);
      },
    );

    testWidgets(
      'when it shows, '
      'then a chat row\'s name and latest message are set at the phone\'s row sizes.',
      (tester) async {
        await pumpList(tester);

        expect(sizeOf(tester, find.text('Search · Larch')), phone.rowName);
        expect(
          sizeOf(tester, find.text(ChatState.search.latest!)),
          phone.rowText,
        );
      },
    );

    testWidgets(
      'when it shows, '
      'then a chat row\'s words keep the phone\'s row padding above and below.',
      (tester) async {
        await pumpList(tester);

        final row = tester.getRect(rowOf('Search · Larch'));
        final words = tester.getRect(
          find.descendant(
            of: rowOf('Search · Larch'),
            matching: find.byType(Table),
          ),
        );
        expect(words.top - row.top, phone.rowPadding.top);
        expect(row.bottom - words.bottom, phone.rowPadding.bottom);
      },
    );

    testWidgets('when it shows, '
        'then the chat rows follow each other the phone\'s rows gap apart.', (
      tester,
    ) async {
      await pumpList(tester);

      expect(
        tester.getRect(rowOf('Design pages · herdr')).top -
            tester.getRect(rowOf('Search · Larch')).bottom,
        phone.rowsGap,
      );
    });

    testWidgets(
      'when it shows, '
      'then Needs you\'s heading keeps the phone\'s section room from the screen\'s edge.',
      (tester) async {
        await pumpList(tester);

        expect(tester.getRect(find.text('NEEDS YOU')).left, phone.section.left);
      },
    );

    testWidgets(
      'when it shows, '
      'then Needs you\'s first row starts the phone\'s section room and rows gap under its heading.',
      (tester) async {
        await pumpList(tester);

        expect(
          tester.getRect(find.byType(NeedRow)).top -
              tester.getRect(find.text('NEEDS YOU')).bottom,
          moreOrLessEquals(phone.section.bottom + phone.rowsGap),
        );
      },
    );

    testWidgets(
      'when it shows, '
      'then the line under Needs you keeps the phone\'s room from the screen\'s edges and from the last row.',
      (tester) async {
        await pumpList(tester);

        final line = tester.getRect(
          find
              .descendant(
                of: find.byType(NeedsYou),
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is ColoredBox &&
                      widget.color == Palette.light.line,
                ),
              )
              .last,
        );
        expect(line.left, phone.divider.left);
        expect(line.right, phoneDrawing.width - phone.divider.right);
        expect(
          line.top - tester.getRect(find.byType(NeedRow)).bottom,
          moreOrLessEquals(phone.divider.top + phone.rowsGap),
        );
      },
    );

    testWidgets(
      'when it shows, '
      'then a row of Needs you holds the phone\'s avatar inside the phone\'s row padding, with its words the phone\'s row spacing after it and its second line at the phone\'s row text size.',
      (tester) async {
        await pumpList(tester);

        final row = find.byType(NeedRow);
        final avatar = tester.getRect(
          find.descendant(of: row, matching: find.byType(ChatAvatar)),
        );
        final words = tester.getRect(
          find.descendant(of: row, matching: find.byType(Table)),
        );
        expect(avatar.width, moreOrLessEquals(phone.avatar));
        expect(avatar.height, moreOrLessEquals(phone.avatar));
        expect(
          avatar.left - tester.getRect(row).left,
          moreOrLessEquals(phone.rowPadding.left),
        );
        expect(words.left - avatar.right, moreOrLessEquals(phone.rowSpacing));
        expect(
          words.top - tester.getRect(row).top,
          moreOrLessEquals(phone.rowPadding.top),
        );
        expect(sizeOf(tester, find.text('Allow? · Retry fix')), phone.rowText);
      },
    );

    testWidgets(
      'when it shows, '
      'then a row of Needs you holds what it asks to run in Geist Mono, the size down the desktop sets it in.',
      (tester) async {
        await pumpList(tester);

        final push = find.descendant(
          of: find.byType(NeedRow),
          matching: find.text('git push origin fix/sync-retry'),
        );
        expect(sizeOf(tester, push), FontSizes.s);
        expect(tester.widget<Text>(push).style!.fontFamily, Fonts.mono);
      },
    );

    testWidgets(
      'when you hover a chat row, '
      'then its ground is the page\'s hover, with the phone\'s row corners, and its avatar is ringed with it.',
      (tester) async {
        await pumpList(tester);
        final row = rowOf('Search · Larch');

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: tester.getCenter(row));
        await tester.pump();
        await settle(tester);

        final ground =
            tester
                    .widget<Container>(
                      find
                          .descendant(of: row, matching: find.byType(Container))
                          .first,
                    )
                    .decoration!
                as BoxDecoration;
        expect(ground.color, Palette.light.hover);
        expect(ground.borderRadius, BorderRadius.circular(phone.rowRadius));
        expect(
          tester
              .widget<ChatAvatar>(
                find.descendant(of: row, matching: find.byType(ChatAvatar)),
              )
              .ring,
          Palette.light.hover,
        );
      },
    );

    testWidgets('when it shows, '
        'then a chat row\'s avatar is ringed with the page.', (tester) async {
      await pumpList(tester);

      expect(
        tester
            .widget<ChatAvatar>(
              find.descendant(
                of: rowOf('Search · Larch'),
                matching: find.byType(ChatAvatar),
              ),
            )
            .ring,
        Palette.light.page,
      );
    });
  });

  group('Given Search\'s chat on the phone,', () {
    testWidgets(
      'when it shows, '
      'then its thread keeps the phone\'s thread padding from the screen\'s sides.',
      (tester) async {
        await pumpSearch(tester);

        expect(
          tester.getRect(bubbleOf(asked)).right,
          phoneDrawing.width - phone.threadPadding.right,
        );
        expect(
          tester.getRect(bubbleOf(ChatState.searchReply)).left,
          phone.threadPadding.left,
        );
      },
    );

    testWidgets(
      'when it shows, '
      'then its newest piece ends the phone\'s thread padding above the composer.',
      (tester) async {
        await pumpSearch(tester);

        expect(
          tester.getRect(find.byType(ThreadView)).bottom -
              tester.getRect(bubbleOf(ChatState.searchReply)).bottom,
          phone.threadPadding.bottom,
        );
      },
    );

    testWidgets('when it shows, '
        'then its pieces stand the phone\'s thread gap apart.', (tester) async {
      await pumpSearch(tester);

      final run = tester.getRect(find.byType(InfoRun));
      final stamp = tester.getRect(
        find.ancestor(of: inThread('14:29'), matching: find.byType(LineBox)),
      );
      expect(stamp.top - run.bottom, phone.threadGap);
    });

    testWidgets('when it shows, '
        'then a long bubble takes the phone\'s share of the thread\'s width.', (
      tester,
    ) async {
      await pumpSearch(tester);

      final thread = phoneDrawing.width - phone.threadPadding.horizontal;
      expect(
        tester.getSize(bubbleOf(ChatState.searchReply)).width,
        moreOrLessEquals(thread * phone.bubbleWidth),
      );
    });

    testWidgets('when it shows, '
        'then a bubble\'s words are set at the phone\'s bubble size.', (
      tester,
    ) async {
      await pumpSearch(tester);

      expect(sizeOf(tester, inThread(ChatState.searchReply)), phone.bubbleText);
    });

    testWidgets(
      'when it shows, '
      'then the composer keeps the phone\'s composer margin from the screen\'s sides and foot.',
      (tester) async {
        await pumpSearch(tester);

        final composer = tester.getRect(
          find
              .descendant(
                of: find.byType(Composer),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(composer.left, phone.composerMargin.left);
        expect(composer.right, phoneDrawing.width - phone.composerMargin.right);
        expect(
          composer.bottom,
          phoneDrawing.height - phone.composerMargin.bottom,
        );
      },
    );

    testWidgets('when it shows, '
        'then what sets no type size of its own is set at the phone\'s base.', (
      tester,
    ) async {
      await pumpSearch(tester);

      expect(
        DefaultTextStyle.of(
          tester.element(find.byType(ThreadView)),
        ).style.fontSize,
        phone.base,
      );
    });
  });

  testWidgets(
    'Given Search\'s chat on the phone, with its history deleted in 12 days, '
    'when it shows, '
    'then the line that says so stands the phone\'s thread gap under the newest piece.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpFrame(
        tester,
        PhoneChat(chat: ChatState.search.id),
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
          expiries: {ChatState.search.id: ChatState.searchExpiresAt},
        ),
      );
      await settle(tester);

      expect(
        tester
                .getRect(
                  find.ancestor(
                    of: find.textContaining("deletes this chat's history"),
                    matching: find.byType(InfoLineRow),
                  ),
                )
                .top -
            tester.getRect(bubbleOf(ChatState.searchReply)).bottom,
        phone.threadGap,
      );
    },
  );

  testWidgets(
    'Given Search\'s chat on the phone, whose stream the server ends, '
    'when it shows, '
    'then the server\'s line stands the phone\'s thread gap under the newest piece.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpFrame(
        tester,
        PhoneChat(chat: ChatState.search.id),
        backend: EndingStreams(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      await settle(tester);

      expect(
        tester
                .getRect(
                  find.ancestor(
                    of: find.text('The server has no such chat'),
                    matching: find.byType(InfoLineRow),
                  ),
                )
                .top -
            tester.getRect(bubbleOf(ChatState.searchReply)).bottom,
        phone.threadGap,
      );
    },
  );

  testWidgets(
    'Given Retry fix asking to push, in a phone\'s window as wide as one gets, 599 px, '
    'when its chat shows, '
    'then its Allow? card spans the thread.',
    (tester) async {
      setWindowSize(tester, const Size(599, 915));
      await pumpFrame(
        tester,
        PhoneChat(chat: ChatState.retryFix.id),
        backend: FakeBackend(
          chats: FailedState.atRest(FailedState.asking),
          threads: {ChatState.retryFix.id: FailedState.thread},
        ),
        clock: Clock.fixed(FailedState.askedAt),
      );
      await tester.pump(motionLimit);
      await tester.pump();

      final card = tester.getRect(cardGround);
      expect(card.left, phone.threadPadding.left);
      expect(card.right, 599 - phone.threadPadding.right);
    },
  );
}
