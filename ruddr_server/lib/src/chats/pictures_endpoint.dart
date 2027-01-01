import 'dart:io' show File, PathNotFoundException;

import 'package:ruddr_client/pictures.dart' show pictureGone;
import 'package:ruddr_client/words_on_github.dart';
import 'package:serverpod/serverpod.dart';

import '../agents/owner_voice.dart';
import '../generated/protocol.dart';
import '../raw_bodies.dart';
import '../services.dart';
import 'chat_images.dart';
import 'picture_drawing.dart';
import 'pictures.dart';

/// The pictures you send, put up once (S795; SPEC §12.2): what the server
/// has of one, before its bytes go by [PictureBytesEndpoint]. Each call
/// refuses an agent's process (§20, Only the app speaks for you).
class PicturesEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it.
  @override
  bool get requireLogin => true;

  /// Begins putting up the picture you pasted or picked as [name], of [size]
  /// bytes, known by its [key], the first 20 digits of their SHA-256 in hex
  /// (`pictureKey`). It answers with its id once the server has it, in
  /// whichever chat, page, note or box, and none of it need go; else with
  /// how much of it came before its connection was cut, for the rest to go
  /// from there: by `PictureCalls.putUp`, as they are.
  ///
  /// Throws `invalid` for one over 20 MB, which never goes.
  Future<PictureUp> begin(Session session, String name, String key, int size) =>
      RuddrServices.ownerVoice.speak(
        session,
        () async => RuddrServices.pictures.begin(name, key, size),
      );
}

/// The bytes of the pictures you send and read, as they are (S795), where
/// Serverpod's calls write them in base64, a third more: its own endpoint
/// that answers raw ([sendAsRaw]), as its cloud storage's is, whose calls
/// carry their arguments in their address. `PictureCalls`, in the client,
/// calls it. It passes the same gates as every call of yours: its token,
/// the Wi-Fi listener's, and your voice's ([OwnerVoice]).
@doNotGenerate
class PictureBytesEndpoint extends Endpoint {
  /// Its name in the address, which [RawBodies] leaves the bodies of.
  static const path = 'pictureBytes';

  @override
  bool get requireLogin => true;

  @override
  bool get sendAsRaw => true;

  /// Takes the body, the bytes of the picture with [key], from its byte
  /// [from] on ([Pictures.take]).
  Future<Response> send(
    Session session, {
    required String name,
    required String key,
    required int size,
    required int from,
  }) async {
    final up = await RuddrServices.ownerVoice.speak(
      session,
      () => RuddrServices.pictures.take(
        name,
        key,
        size,
        from,
        RawBodies.of(session),
      ),
    );
    return Response.ok(
      body: Body.fromString(
        SerializationManager.encodeForProtocol(up),
        mimeType: MimeType.json,
      ),
    );
  }

  /// The picture [id] of [chat], of the notes of [page], of [note], or with
  /// none of them, of your boxes; no bigger than what covers [width] by
  /// [height] of the screen's own pixels, or as it is where that takes fewer
  /// bytes ([Pictures.read]). A device may keep it for good: what's at an
  /// address never changes. `x-picture-size` says how large the whole one is,
  /// as `4032x3024`.
  Future<Response> read(
    Session session, {
    required String id,
    int? chat,
    int? page,
    String? note,
    int? width,
    int? height,
  }) => RuddrServices.ownerVoice.checked(session, () async {
    final folder = switch ((chat, page, note)) {
      (final chat?, _, _) => ImageFolder.chat(chat),
      (_, final page?, _) => await RuddrServices.pages.imagesOf(page),
      (_, _, final note?) => ImageFolder.note(note.toLowerCase()),
      _ => ImageFolder.drafts,
    };
    final picture = await RuddrServices.pictures.read(
      folder,
      id,
      width: width,
      height: height,
    );
    return Response.ok(
      body: await _bodyOf(picture),
      headers: Headers.build((headers) {
        headers['cache-control'] = ['private, max-age=31536000, immutable'];
        if (picture.whole case (:final width, :final height)) {
          headers['x-picture-size'] = ['${width}x$height'];
        }
      }),
    );
  });

  /// The picture at [address] in the words on GitHub that [words] names, no
  /// bigger than what fits inside [width] by [height] of the screen's own pixels,
  /// or as it is where that takes fewer bytes (S1037; [GitHubPictures.read]).
  /// `x-picture-key` is the whole one's key, `x-picture-lasts` whether what's at
  /// that address never changes, and `x-picture-size` as [read] says.
  Future<Response> github(
    Session session, {
    required Map<String, String?> words,
    required String address,
    int? width,
    int? height,
  }) => RuddrServices.ownerVoice.checked(session, () async {
    final said = GitHubWords.of(words);
    if (said == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'the call names no words on GitHub',
      );
    }
    final (:path, :key, :lasts) = await RuddrServices.gitHubPictures.read(
      said,
      address,
    );
    final PictureDrawing picture;
    try {
      picture = await RuddrServices.pictures.within(
        path,
        width: width,
        height: height,
      );
    } on PathNotFoundException {
      // Its issue closed meanwhile.
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: pictureGone(key),
      );
    }
    return Response.ok(
      body: await _bodyOf(picture),
      headers: Headers.build((headers) {
        headers['cache-control'] = ['private, no-store'];
        headers['x-content-type-options'] = ['nosniff'];
        headers['x-picture-key'] = [key];
        headers['x-picture-lasts'] = ['$lasts'];
        if (picture.whole case (:final width, :final height)) {
          headers['x-picture-size'] = ['${width}x$height'];
        }
      }),
    );
  });

  static Future<Body> _bodyOf(PictureDrawing picture) async {
    final type = MimeType.parse(picture.type);
    if (picture.smaller case final bytes?) {
      return Body.fromData(bytes, mimeType: type);
    }
    final file = File(picture.path);
    return Body.fromDataStream(
      file.openRead().cast(),
      contentLength: await file.length(),
      mimeType: type,
    );
  }

  /// Puts it among [endpoints], [server]'s, whose generated ones know only
  /// calls with JSON.
  static void addTo(EndpointDispatch endpoints, Server server) {
    final endpoint = PictureBytesEndpoint()..initialize(server, path, null);
    endpoints.connectors[path] = EndpointConnector(
      name: path,
      endpoint: endpoint,
      methodConnectors: {
        'send': MethodConnector(
          name: 'send',
          params: _params(['name', 'key', 'size', 'from']),
          call: (session, params) => endpoint.send(
            session,
            name: params['name'] as String,
            key: params['key'] as String,
            size: _number(params, 'size')!,
            from: _number(params, 'from')!,
          ),
        ),
        'read': MethodConnector(
          name: 'read',
          params: _params(
            ['id'],
            maybe: ['chat', 'page', 'note', 'width', 'height'],
          ),
          call: (session, params) => endpoint.read(
            session,
            id: params['id'] as String,
            chat: _number(params, 'chat'),
            page: _number(params, 'page'),
            note: params['note'] as String?,
            width: _number(params, 'width'),
            height: _number(params, 'height'),
          ),
        ),
        'github': MethodConnector(
          name: 'github',
          params: _params(
            ['said', 'repository', 'number', 'address'],
            maybe: ['words', 'width', 'height'],
          ),
          call: (session, params) => endpoint.github(
            session,
            words: {
              for (final name in ['said', 'repository', 'number', 'words'])
                name: params[name] as String?,
            },
            address: params['address'] as String,
            width: _number(params, 'width'),
            height: _number(params, 'height'),
          ),
        ),
      },
    );
  }

  /// The arguments of a call's address, each a word there.
  static Map<String, ParameterDescription> _params(
    List<String> names, {
    List<String> maybe = const [],
  }) => {
    for (final name in names)
      name: ParameterDescription(name: name, type: String, nullable: false),
    for (final name in maybe)
      name: ParameterDescription(name: name, type: String, nullable: true),
  };

  static int? _number(Map<String, dynamic> params, String name) =>
      switch (params[name]) {
        null => null,
        final String word =>
          int.tryParse(word) ??
              (throw InvalidParametersException('$name is no number: $word')),
        _ => throw InvalidParametersException('$name is no number'),
      };
}
