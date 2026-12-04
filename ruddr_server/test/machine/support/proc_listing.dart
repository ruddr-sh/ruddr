import 'dart:async';
import 'dart:io';

/// A folder of `/proc` at [path] as its listings read when one of its
/// entries goes while it's listed (S251, S320), a process ending or a
/// descriptor closing. The kernel's race can't be timed, so the listings
/// are the ones it gives then: a listing that goes on (`list`) gives the
/// error of [went]'s entry, then [after], the entries still there; the
/// first listing at once (`listSync`) stops at that error, as Dart's does,
/// and each one after lists [after], the entry gone.
final class ListingAfterOneWent implements Directory {
  ListingAfterOneWent(this.path, {required this.went, required this.after});

  @override
  final String path;

  final FileSystemException went;
  final List<FileSystemEntity> after;

  var _listedAtOnce = false;

  @override
  Future<bool> exists() async => true;

  @override
  Stream<FileSystemEntity> list({
    bool recursive = false,
    bool followLinks = true,
  }) {
    final listing = StreamController<FileSystemEntity>()..addError(went);
    after.forEach(listing.add);
    unawaited(listing.close());
    return listing.stream;
  }

  @override
  List<FileSystemEntity> listSync({
    bool recursive = false,
    bool followLinks = true,
  }) {
    if (_listedAtOnce) return after;
    _listedAtOnce = true;
    throw went;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
