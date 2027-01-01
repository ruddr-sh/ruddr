import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart' show immutable;
import 'package:ruddr_client/words_on_github.dart';

import 'chat.dart';
import 'page.dart' show PageId;

/// Where a picture is, which the server reads it from: where you sent it
/// ([PictureOfYours]), or in words on GitHub ([InGitHubWords]).
@immutable
sealed class PictureAt {
  const PictureAt();
}

/// Where a picture you sent is: a chat, a page's notes, a project's note, or your
/// boxes.
sealed class PictureOfYours extends PictureAt {
  const PictureOfYours();
}

/// Of a message of yours in [chat], or of a thread or a decision of its.
final class InChat extends PictureOfYours {
  const InChat(this.chat);

  final ChatId chat;

  @override
  bool operator ==(Object other) => other is InChat && other.chat == chat;

  @override
  int get hashCode => Object.hash(InChat, chat);
}

/// Of a note on [page], wherever the server keeps it: its chat's, or the
/// review's own while no chat holds it (S567).
final class OnPage extends PictureOfYours {
  const OnPage(this.page);

  final PageId page;

  @override
  bool operator ==(Object other) => other is OnPage && other.page == page;

  @override
  int get hashCode => Object.hash(OnPage, page);
}

/// Of the project's note [note] (L114).
final class InNote extends PictureOfYours {
  const InNote(this.note);

  final String note;

  @override
  bool operator ==(Object other) => other is InNote && other.note == note;

  @override
  int get hashCode => Object.hash(InNote, note);
}

/// Of one of your boxes, or of a message you staged (S748).
final class InBoxes extends PictureOfYours {
  const InBoxes();
}

/// In [words] said on GitHub, whose page there is [url] (A813; github.md, *GitHub's
/// words*): one is named by its address, as they have it.
final class InGitHubWords extends PictureAt {
  const InGitHubWords._(this.words, this.url);

  /// Those whose page is [url], an issue's, a pull request's, a comment's or a
  /// review's; null for one that names no words, and for none.
  static InGitHubWords? at(String? url) =>
      switch (url == null ? null : GitHubWords.at(url)) {
        final words? => InGitHubWords._(words, url!),
        null => null,
      };

  final GitHubWords words;
  final String url;

  /// What a device knows the picture at [address] in them by: its address, which
  /// is the same picture in any words, but for one that names no site.
  String nameOf(String address) => Uri.tryParse(address)?.hasAuthority ?? false
      ? address
      : '${words.repository} $address';

  @override
  bool operator ==(Object other) => other is InGitHubWords && other.url == url;

  @override
  int get hashCode => Object.hash(InGitHubWords, url);
}

/// The room a picture covers, in the screen's own pixels; for one on GitHub, what
/// it fits inside.
typedef PictureRoom = ({int width, int height});

/// A picture as it's read, by its bytes, whole or drawn no larger than the
/// room asked for; and how large the [whole] one is, in pixels, null where
/// only its bytes say.
typedef Picture = ({Uint8List bytes, Size? whole});
