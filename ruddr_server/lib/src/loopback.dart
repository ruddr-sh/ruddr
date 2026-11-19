import 'dart:io';

/// Runs [body] with every server socket it binds to a wildcard address bound
/// to 127.0.0.1 instead.
///
/// Serverpod 4.1.1 always binds `::`, every interface, and has no setting for
/// it. The server controls agents, which means shell access (SPEC §15), so it
/// listens on the loopback only: Windows reaches it through WSL's localhost
/// forwarding and the phone through `tailscale serve` (SPEC §14).
///
/// Sockets bound to a specific address keep it. Everything else in `dart:io`
/// answers as it does outside, the async file-type checks too (S127).
Future<T> onLoopbackOnly<T>(Future<T> Function() body) =>
    IOOverrides.runWithIOOverrides(body, _LoopbackOnly());

final class _LoopbackOnly extends IOOverrides {
  /// The type of what's at [path], as [FileSystemEntity.typeSync] tells it:
  /// what `FileSystemEntity.type`, `isDirectory`, `isFile`, `isLink` and
  /// `Link.exists` answer in the server.
  ///
  /// Under any override, as of Dart 3.12.2, the base answers `notFound`
  /// for every path, a folder and a file too: it hands the path's bytes to
  /// the IO service without the NUL they end in outside an override.
  @override
  Future<FileSystemEntityType> fseGetType(
    String path,
    bool followLinks,
  ) async => super.fseGetTypeSync(path, followLinks);

  @override
  Future<ServerSocket> serverSocketBind(
    dynamic address,
    int port, {
    int backlog = 0,
    bool v6Only = false,
    bool shared = false,
  }) => super.serverSocketBind(
    _isWildcard(address) ? InternetAddress.loopbackIPv4 : address,
    port,
    backlog: backlog,
    v6Only: v6Only,
    shared: shared,
  );

  static bool _isWildcard(Object? address) => switch (address) {
    InternetAddress(type: InternetAddressType.IPv4 || InternetAddressType.IPv6)
        when address.rawAddress.every((byte) => byte == 0) =>
      true,
    '::' || '0.0.0.0' => true,
    _ => false,
  };
}
