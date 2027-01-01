/// The calls that carry a picture's bytes as they are (S795; SPEC §12.2),
/// up and down, which Serverpod's own write in base64, a third more. Apart
/// from the client's main library, as only the app sends pictures.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'call_connections.dart' show CallCut, JudgesItself;
import 'pictures.dart';
import 'ruddr_client.dart';
import 'server_lacks.dart';
import 'words_on_github.dart';

/// Where a picture is read from: a chat's message, a note on a page, a note
/// on a project, or your boxes. One with a key ([pictureKeyOf]) is found
/// wherever it's held, should the place have it no more.
final class PicturePlace {
  /// Chat [id]'s: a message's, a thread's, a decision's, a file's or a state
  /// question's.
  const PicturePlace.chat(int id) : this._('chat', id);

  /// Page [id]'s notes': a page's, an issue's or a review's.
  const PicturePlace.page(int id) : this._('page', id);

  /// Note [id]'s, a project's.
  const PicturePlace.note(String id) : this._('note', id);

  /// Your boxes': a draft's or a staged message's.
  const PicturePlace.boxes() : this._(null, null);

  const PicturePlace._(this._kind, this._id);

  final String? _kind;
  final Object? _id;
}

/// A picture as the server gave it: its [bytes], whole or drawn smaller, and
/// how large the whole one is, the right way up; null where the server
/// couldn't tell, as one before S795.
typedef PictureRead = ({Uint8List bytes, ({int width, int height})? whole});

/// A picture in words on GitHub as the server gave it (S1037): its [bytes], and
/// how large the whole one is, as [PictureRead]'s are; the whole one's [key], its
/// [pictureKey]; and whether it [lasts], one put up on GitHub, whose bytes at
/// that address never change. Another site's may, as a badge does: what a device
/// keeps of it says something old in a while. [whole] is null for an SVG too.
typedef GitHubPictureRead = ({
  Uint8List bytes,
  ({int width, int height})? whole,
  String key,
  bool lasts,
});

/// Sends pictures to the server, and reads them back. An older server is
/// told apart by itself, and gets the calls it knows.
final class PictureCalls {
  /// Calls the server of [client], asked at each call, as the way to it may
  /// change. A call goes on for as long as its bytes move, however slowly,
  /// and one where none did for [silence] ends as one the connection cut. On
  /// the app's own connections (A638), one on its way up whose connection may be
  /// gone, the server heard again on another, ends sooner, where none of it
  /// gets there any more ([_Quiet.doubts]). [refuses] tells the server's
  /// refusal by what [client]'s calls throw for one: its [AgentException],
  /// unless that client gives another, as the app's does.
  PictureCalls(
    this.client, {
    http.Client Function() connect = http.Client.new,
    this.silence = const Duration(seconds: 20),
    bool Function(Object error) refuses = _isRefusal,
  }) : _connect = connect,
       _refuses = refuses;

  static bool _isRefusal(Object error) => error is AgentException;

  final Client Function() client;
  final bool Function(Object error) _refuses;
  final Duration silence;
  final http.Client Function() _connect;

  /// Made as it's first needed, in the isolate that calls.
  late final _http = _connect();

  /// Puts the picture that [bytes] are up, pasted or picked as [name], and
  /// returns its id, which a draft, a staged message, a note, an answer and
  /// a send name it by. The server is asked first what it has: one it holds
  /// anywhere sends nothing, and one that was cut goes on from there.
  /// [onSent] hears how many of its bytes went, as the connection takes
  /// them, and how many are there whenever the server is asked: fewer, on a
  /// slow way that holds the rest. [key] is its [pictureKey] where the caller
  /// has it already; else it's read here, on the isolate that calls.
  ///
  /// Throws [AgentException] `invalid` for one it never takes, over 20 MB or
  /// not a picture, with why; [ServerpodClientException] for a connection
  /// that was cut, to go on by the same call; [ServerLacks] for a server from
  /// before S748, which keeps a picture only as what holds it is sent, with
  /// none of its bytes sent.
  Future<String> putUp(
    String name,
    Uint8List bytes, {
    String? key,
    void Function(int there)? onSent,
  }) async {
    key ??= pictureKey(bytes);
    final PictureUp up;
    try {
      up = await _begin(name, key, bytes.length);
    } on ServerLacks {
      return _olderPutUp(name, bytes);
    }
    if (up.id case final id?) return id;
    final answer = await _call(
      'POST',
      'send',
      {
        'name': name,
        'key': key,
        'size': '${bytes.length}',
        'from': '${up.got}',
      },
      body: Uint8List.sublistView(bytes, up.got),
      from: up.got,
      onSent: onSent,
      there: () async => (await _begin(name, key!, bytes.length)).got,
    );
    final sent = PictureUp.fromJson(
      jsonDecode(utf8.decode(await _bytesOf(answer))) as Map<String, dynamic>,
    );
    return sent.id ??
        (throw const ServerpodClientNetworkException(
          'The picture didn\'t come whole',
        ));
  }

  /// Puts the picture that [bytes] are up as a server before S795 takes it,
  /// whole. It's asked first with none of them, once, which it refuses, as
  /// one from before S748 lacks this call too, and would hear them for
  /// nothing.
  Future<String> _olderPutUp(String name, Uint8List bytes) async {
    Future<String> send(ByteData bytes) => _told(
      'drafts.putUp',
      () => client().drafts.putUp(ChatImage(name: name, bytes: bytes)),
    );
    if (!_olderKeeps) {
      try {
        await send(ByteData(0));
      } on Exception catch (error) {
        // No picture: it has the call.
        if (!_refuses(error)) rethrow;
      }
      _olderKeeps = true;
    }
    return send(ByteData.sublistView(bytes));
  }

  Future<PictureUp> _begin(String name, String key, int size) => _told(
    'pictures.begin',
    () => client().pictures.begin(name, key, size),
  );

  /// What [ask], [call] of the generated client, gives; [ServerLacks] from a
  /// server without it.
  static Future<T> _told<T>(String call, Future<T> Function() ask) async {
    try {
      return await ask();
    } on Exception catch (error, stack) {
      Error.throwWithStackTrace(ServerLacks.asTold(error, call), stack);
    }
  }

  /// Whether an older server was found to keep pictures of a draft.
  var _olderKeeps = false;

  /// Reads the picture [id] of [place]: whole, or no bigger than what covers
  /// [width] by [height] of the screen's own pixels, either of them alone
  /// for a side that isn't cropped. It comes as it is when it's no bigger
  /// than that, moves, or takes fewer bytes so, as a flat screenshot does:
  /// decode it at the size it's drawn.
  ///
  /// Throws [AgentException] `notFound` for one the server keeps no more.
  Future<PictureRead> read(
    String id, {
    required PicturePlace place,
    int? width,
    int? height,
  }) async {
    final http.StreamedResponse answer;
    try {
      answer = await _call('GET', 'read', {
        'id': id,
        ?place._kind: '${place._id}',
        'width': ?width?.toString(),
        'height': ?height?.toString(),
      });
    } on ServerLacks {
      return (bytes: await _olderRead(id, place), whole: null);
    }
    return (bytes: await _bytesOf(answer), whole: _wholeOf(answer));
  }

  /// How large the whole picture is that [answer] brings, or draws smaller.
  static ({int width, int height})? _wholeOf(http.BaseResponse answer) =>
      switch (answer.headers['x-picture-size']?.split('x')) {
        [final width, final height] => (
          width: int.parse(width),
          height: int.parse(height),
        ),
        _ => null,
      };

  /// Reads the picture at [address] in [words], said on GitHub (S1037): whole, or
  /// no bigger than what fits inside [width] by [height] of the screen's own
  /// pixels, either of them alone for a side with no bound. [address] is the
  /// picture's as those words have it: an `img`'s `src` with its `&amp;` undone, or
  /// Markdown's own; for the dark theme, the first in the `srcset` of the `source`
  /// for it. The PC finds it by that in GitHub's own rendering of them, and asks
  /// GitHub alone, once: what it has comes from there.
  ///
  /// Throws [AgentException], what it says fit for a person: `unavailable` with
  /// no way to GitHub, and `failed` where GitHub refused, its limit's end with it,
  /// which another try may mend, or didn't send it, as a private repository's own
  /// file, which your login alone opens; `notFound` for one those words hold no more, or
  /// whose words are gone, `gone` for one GitHub has no more, and `invalid` for
  /// one over 20 MB, or that's no picture. [ServerLacks] from an older server.
  Future<GitHubPictureRead> readGitHub(
    GitHubWords words,
    String address, {
    int? width,
    int? height,
  }) async {
    final answer = await _call('POST', 'github', {
      ...words.toQuery(),
      'address': address,
      'width': ?width?.toString(),
      'height': ?height?.toString(),
    });
    return (
      bytes: await _bytesOf(answer),
      whole: _wholeOf(answer),
      key: answer.headers['x-picture-key']!,
      lasts: answer.headers['x-picture-lasts'] == 'true',
    );
  }

  /// The picture [id] of [place] as a server before S795 gives it, whole.
  Future<Uint8List> _olderRead(String id, PicturePlace place) async {
    final bytes = await switch ((place._kind, place._id)) {
      ('chat', final int chat) => client().chat.image(chat, id),
      ('page', final int page) => client().pages.image(page, id),
      ('note', final String note) => client().notes.image(note, id),
      _ => client().drafts.image(id),
    };
    return Uint8List.sublistView(bytes);
  }

  /// Ends the connections it keeps.
  void close() => _http.close();

  /// Calls [method], [body] its bytes, if any, the picture's from its byte
  /// [from] on. It ends once nothing moved for [silence]: neither what the
  /// connection took of them, nor what's [there] at the other end. [onSent]
  /// hears both.
  Future<http.StreamedResponse> _call(
    String verb,
    String method,
    Map<String, String> query, {
    Uint8List? body,
    int from = 0,
    void Function(int there)? onSent,
    Future<int> Function()? there,
  }) async {
    // Its key first, which waits until the app is paired: the way to the
    // server is the one there is by then (A614).
    final String? token;
    try {
      token = await client().authKeyProvider?.authHeaderValue;
    } on Exception catch (error) {
      throw _cut(error);
    }
    final server = client();
    final silent = Completer<void>();
    final quiet = _Quiet(
      silence,
      silent.complete,
      there: there,
      from: from,
      whole: from + (body?.length ?? 0),
      onMoved: onSent,
    );
    final request = _Request(
      verb,
      Uri.parse(
        server.host,
      ).resolve('pictureBytes/$method').replace(queryParameters: query),
      body: body,
      abortTrigger: silent.future,
      onSent: (sent) {
        quiet.heard();
        onSent?.call(from + sent);
      },
      doubted: quiet.doubts,
    );
    final http.StreamedResponse answer;
    try {
      if (token != null) request.headers['authorization'] = token;
      answer = await _http.send(request);
    } on Exception catch (error) {
      throw quiet.gone ? const CallCut() : _cut(error);
    } finally {
      quiet.end();
    }
    if (answer.statusCode == 200) return answer;
    throw _refusalOf(
      server,
      answer.statusCode,
      utf8.decode(await _bytesOf(answer), allowMalformed: true),
      'pictureBytes.$method',
    );
  }

  Future<Uint8List> _bytesOf(http.StreamedResponse answer) async {
    final bytes = BytesBuilder(copy: false);
    try {
      await answer.stream.timeout(silence).forEach(bytes.add);
    } on Exception catch (error) {
      throw _cut(error);
    }
    return bytes.takeBytes();
  }

  /// [error], what a connection's end threw, as Serverpod's calls throw it.
  static Exception _cut(Object error) =>
      error is ServerpodClientNetworkException
      ? error
      : ServerpodClientNetworkException('$error');

  /// The server's refusal of [call], as Serverpod's own calls throw it: its
  /// exception in [data], else by [status]; [ServerLacks] from one without it.
  static Exception _refusalOf(
    Client server,
    int status,
    String data,
    String call,
  ) {
    try {
      final said = server.serializationManager.decodeWithType(data);
      if (said is SerializableException) return said;
    } on Object {
      // Words of Serverpod's own.
    }
    return ServerLacks.ofAnswer(status, data, call);
  }
}

/// A call that carries [body], if any, a part at a time as the connection
/// takes it, telling [onSent] how much went. It's [doubted] where it may find
/// out by itself whether its connection is gone.
final class _Request extends http.BaseRequest
    with http.Abortable
    implements JudgesItself {
  _Request(
    super.method,
    super.url, {
    required this.body,
    required this.abortTrigger,
    required this.onSent,
    required this.doubted,
  }) {
    contentLength = body?.length ?? 0;
    if (body != null) headers['content-type'] = 'application/octet-stream';
  }

  final Uint8List? body;
  final void Function(int sent) onSent;
  final bool Function() doubted;

  @override
  bool judges() => doubted();

  @override
  final Future<void> abortTrigger;

  /// How much goes at a time.
  static const _part = 64 * 1024;

  @override
  http.ByteStream finalize() {
    super.finalize();
    return http.ByteStream(_parts(body ?? Uint8List(0)));
  }

  Stream<Uint8List> _parts(Uint8List body) async* {
    for (var at = 0; at < body.length; at += _part) {
      final to = min(at + _part, body.length);
      yield Uint8List.sublistView(body, at, to);
      onSent(to);
    }
  }
}

/// Tells once nothing was [heard] for a while.
///
/// What a connection took isn't there yet: a phone's own buffers and those
/// of the way hold a megabyte and more, which a slow one takes minutes to
/// carry, with nothing heard meanwhile. So a call that sends asks as it
/// waits, four times in that while, how much is there, and more than before
/// is a sign of life, told to [_onMoved].
final class _Quiet {
  _Quiet(
    this._after,
    this._tell, {
    Future<int> Function()? there,
    int from = 0,
    int whole = 0,
    void Function(int there)? onMoved,
  }) : _askThere = there,
       _whole = whole,
       _there = from,
       _onMoved = onMoved {
    heard();
  }

  final Duration _after;
  final void Function() _tell;
  final Future<int> Function()? _askThere;
  final void Function(int there)? _onMoved;

  /// How much there is of it; and how much was there as it was last asked.
  final int _whole;
  int _there;
  Timer? _timer;
  Timer? _asks;
  var _asking = false;

  void heard() {
    end();
    _timer = Timer(_after, () {
      end();
      _tell();
    });
    if (_askThere case final there?) {
      _asks = Timer.periodic(_after ~/ 4, (_) => _ask(there));
    }
  }

  /// Whether it's finding out if its connection is gone, and whether it is.
  var _doubts = false;
  var gone = false;

  /// Its connection may be gone, the server heard again on another: whether it
  /// finds that out, as one on its way up does ([_doubt]).
  bool doubts() {
    final there = _askThere;
    if (there == null || _timer == null) return false;
    if (!_doubts) unawaited(_doubt(there));
    return true;
  }

  /// What the connection took says nothing of whether it's gone, as a gone one
  /// takes a while more. What's there does, as the server is asked on another:
  /// it goes on where there's more of it than as it was first told, and ends
  /// where there's none a fifth of its while later, long enough for what a slow
  /// line loses to go twice. One that's all there waits for its answer alone,
  /// which one more ask is long enough for. An ask that's slow itself says
  /// nothing either, as behind the picture on that same slow line.
  Future<void> _doubt(Future<int> Function() there) async {
    _doubts = true;
    final within = _after ~/ 5;
    int? first;
    final since = Stopwatch();
    while (_timer != null) {
      try {
        final now = await there();
        if (_timer == null) return;
        if (first == null) {
          first = now;
          since.start();
        } else if (now > first) {
          _there = now;
          _onMoved?.call(now);
          heard();
          _doubts = false;
          return;
        } else if (now >= _whole || since.elapsed >= within) {
          gone = true;
          end();
          return _tell();
        }
      } on Exception {
        // No answer is no sign of life, nor of its end.
      }
      await Future<void>.delayed(within ~/ 8);
    }
  }

  Future<void> _ask(Future<int> Function() there) async {
    if (_asking) return;
    _asking = true;
    try {
      final now = await there();
      if (_asks == null || now <= _there) return;
      _there = now;
      _onMoved?.call(now);
      heard();
    } on Exception {
      // No answer is no sign of life.
    } finally {
      _asking = false;
    }
  }

  void end() {
    _timer?.cancel();
    _asks?.cancel();
    _timer = _asks = null;
  }
}
