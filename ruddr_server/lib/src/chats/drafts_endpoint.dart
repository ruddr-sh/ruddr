import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import 'box_drafts.dart' show draftTyped;

/// What you're writing in every box of Ruddr's but a chat's own, whose words
/// go by `chat.setDraft`, and an issue's, by `issues.setDraft` (S748;
/// chat.md, *Your draft follows you*): each by its place, the same on each of
/// your devices. Each call refuses an agent's process (§20, Only the app
/// speaks for you). Errors are [AgentException]s.
class DraftsEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it.
  @override
  bool get requireLogin => true;

  /// Every box that holds something, then each as it changes.
  Stream<DraftsEvent> watch(Session session) => RuddrServices.ownerVoice
      .checkedStream(session, () => RuddrServices.drafts.watch());

  /// Replaces what the box at [place] holds, as you typed it on a device:
  /// its [text], its [images] in their places, its [chips], a new thread's
  /// [title], what a new chat is set to, [newChat], and what the app keeps
  /// beside them, [extra]. The last write wins, whichever device it came
  /// from. With no words, pictures, title or [newChat] it holds nothing: a
  /// new chat you haven't begun keeps what it's set to with no words too, and
  /// goes once [newChat] is null. Returns the draft stored, numbered, which
  /// [watch] tells every device.
  ///
  /// What a device held while it couldn't reach the server says how long ago
  /// you typed it, [typedAgo], and over which draft of the box, by its
  /// number, [typedOver], null for none it knew: one written meanwhile and
  /// typed or cleared after it, on another device, stays, and is what this
  /// returns. A write the device didn't hold, or one from an older app,
  /// gives neither. One that gives [typedOver] alone, with nothing in it, takes
  /// out the draft of that number, as a message that waited for the server took
  /// it, and leaves any written since, whenever it was typed.
  ///
  /// [write] says which of the device's own writes it is, by its count of them:
  /// one that comes once a later one of its did, as after a network that went
  /// silent, leaves the box as it is, and returns what stands (S832). Null from
  /// an app that doesn't count them, which goes by when it was typed alone.
  ///
  /// A new chat's box whose chat started is that chat's own: a write that
  /// comes late, as from your other device, is its chat's draft
  /// (`chat.setDraft`), and is answered as one, its number past any the box
  /// had.
  ///
  /// Throws `notFound` for a chat or a thread that's gone, or a picture the
  /// server keeps no more, by its id: put it up again; `invalid` for a kind
  /// of place it doesn't know.
  Future<ChatDraft> set(
    Session session,
    DraftPlace place,
    String text, {
    List<DraftImage>? images,
    List<MessageChip>? chips,
    String? title,
    NewChatDraft? newChat,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    DraftWrite? write,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.drafts.set(
      place,
      text,
      images: images ?? const [],
      chips: chips ?? const [],
      title: title,
      newChat: newChat,
      extra: extra,
      typed: draftTyped(typedAgo, typedOver, write),
    );
  });

  /// Keeps [image], as you paste it into any box, a chat's and an issue's
  /// too, and returns its id: what a draft names it by ([DraftImage]), and
  /// what a message takes it by in place of its bytes ([ChatImage.id]). One
  /// over 20 MB, or not a PNG, JPEG, GIF or WebP by its bytes, is `invalid`.
  /// One that no draft and no staged message has held for a day goes. For an
  /// app before S795, whose bytes go in base64: `pictures.begin` since.
  Future<String> putUp(Session session, ChatImage image) => RuddrServices
      .ownerVoice
      .speak(session, () async => RuddrServices.drafts.putUp(image));

  /// The bytes of the picture [id] ([putUp]), for your other devices, those
  /// before S795.
  ///
  /// Throws `notFound` for one the server keeps no more.
  Future<ByteData> image(Session session, String id) =>
      RuddrServices.ownerVoice.speak(
        session,
        () => RuddrServices.drafts.image(id),
      );
}
