import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'fixtures.dart';
import 'mention_fixtures.dart';

/// A chat written by its number, as agents write one (L181): Design pages'
/// thread on the mentions page's chats, with Payments, chat 26, beside
/// them, at the page's 19:31. Its lines are made up, as the page's are.
abstract final class ChatNumbers {
  /// Payments, kestrel's coordinator on the app's plans: chat 26.
  static final payments = Chat(
    id: const ChatId(26),
    name: 'Payments',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    seed: 'a2p6',
    role: 'coordinator',
    latest: 'The plans show in the app.',
    latestAt: MentionsPage.at(18, 40),
  );

  /// Marketing, kestrel's coordinator on the posts: chat 25.
  static final marketing = Chat(
    id: const ChatId(25),
    name: 'Marketing',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    seed: 'm4k2',
    role: 'coordinator',
    latest: 'The posts are drafted.',
    latestAt: MentionsPage.at(18, 20),
  );

  /// Landing, kestrel's coordinator on the landing page: chat 27.
  static final landing = Chat(
    id: const ChatId(27),
    name: 'Landing',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    seed: 'l9d5',
    role: 'coordinator',
    latest: 'The headlines are in.',
    latestAt: MentionsPage.at(18, 10),
  );

  /// The mentions page's chats, Payments, Marketing and Landing.
  static final chats = [...MentionsPage.chats, payments, marketing, landing];

  /// Design pages' agent's word at 19:20, its words [text].
  static AgentMessage says(String text) => AgentMessage(
    id: 'says',
    at: MentionsPage.at(19, 20),
    messageId: 'says',
    text: text,
  );

  /// Your message at 19:21, its words [text].
  static YourMessage yours(String text) =>
      YourMessage(id: 'yours', at: MentionsPage.at(19, 21), text: text);

  /// [chats], Payments and the rest, with Design pages' thread its first
  /// word, then [thread].
  static FakeBackend backend(List<ThreadItem> thread, {List<Chat>? chats}) =>
      FakeBackend(
        chats: chats ?? ChatNumbers.chats,
        threads: {
          MentionsPage.designPages.id: [MentionsPage.landed, ...thread],
        },
      );
}
