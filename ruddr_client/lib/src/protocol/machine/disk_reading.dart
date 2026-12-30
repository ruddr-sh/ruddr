/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../machine/project_disk.dart' as _i5v0t31g;

/// Where the disk goes (S144; machine.md, Where it's kept), as one walk
/// measured it, in bytes: each project with everything it holds, Ruddr's
/// own data, and the rest. A figure the walk couldn't take is null.
abstract class DiskReading
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DiskReading._({
    required this.at,
    required this.projects,
    this.ruddr,
    this.wslOther,
    this.windowsOther,
    this.wslFree,
    this.other,
    this.diskName,
  });

  factory DiskReading({
    required DateTime at,
    required List<_i5v0t31g.ProjectDisk> projects,
    int? ruddr,
    int? wslOther,
    int? windowsOther,
    int? wslFree,
    int? other,
    String? diskName,
  }) = _DiskReadingImpl;

  factory DiskReading.fromJson(Map<String, dynamic> jsonSerialization) {
    return DiskReading(
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      projects: _iiuo4gst.Protocol().deserialize<List<_i5v0t31g.ProjectDisk>>(
        jsonSerialization['projects'],
      ),
      ruddr: jsonSerialization['ruddr'] as int?,
      wslOther: jsonSerialization['wslOther'] as int?,
      windowsOther: jsonSerialization['windowsOther'] as int?,
      wslFree: jsonSerialization['wslFree'] as int?,
      other: jsonSerialization['other'] as int?,
      diskName: jsonSerialization['diskName'] as String?,
    );
  }

  /// When the walk that measured it ended.
  DateTime at;

  /// Each project, in the order they were made.
  List<_i5v0t31g.ProjectDisk> projects;

  /// Ruddr's own data folder: its database, chats' images, pages and
  /// its install.
  int? ruddr;

  /// Where WSL runs inside Windows: what WSL uses inside its disk, less
  /// the projects and Ruddr; null on a machine of its own.
  int? wslOther;

  /// Where WSL runs inside Windows: the main disk's used space, less WSL's
  /// disk image. That's Windows' part where the main disk is its own, C:;
  /// where it's another ([Machine.windowsDrive]; S920), what else lies on
  /// that one, and Windows' part is all that's used on its own. Which disk
  /// it was is [diskName]'s to say. Null on a machine of its own, or
  /// without Windows' loop.
  int? windowsOther;

  /// Where WSL runs inside Windows: what WSL's disk image holds beyond
  /// what WSL uses inside it, free until it's compacted.
  int? wslFree;

  /// On a machine of its own, a Mac or Linux: its main disk's used
  /// space, less the projects and Ruddr; null where WSL runs in Windows.
  int? other;

  /// The main disk as this walk had it, by the name [Machine.diskName]
  /// gives it, "C:" or "L:" (S920): the one [windowsOther] and [other] are
  /// of, whatever the machine's own readings say by now. Null where it
  /// wasn't read, and from a server before S920.
  String? diskName;

  /// Returns a shallow copy of this [DiskReading]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DiskReading copyWith({
    DateTime? at,
    List<_i5v0t31g.ProjectDisk>? projects,
    int? ruddr,
    int? wslOther,
    int? windowsOther,
    int? wslFree,
    int? other,
    String? diskName,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DiskReading',
      'at': at.toJson(),
      'projects': projects.toJson(valueToJson: (v) => v.toJson()),
      if (ruddr != null) 'ruddr': ruddr,
      if (wslOther != null) 'wslOther': wslOther,
      if (windowsOther != null) 'windowsOther': windowsOther,
      if (wslFree != null) 'wslFree': wslFree,
      if (other != null) 'other': other,
      if (diskName != null) 'diskName': diskName,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DiskReading',
      'at': at.toJson(),
      'projects': projects.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (ruddr != null) 'ruddr': ruddr,
      if (wslOther != null) 'wslOther': wslOther,
      if (windowsOther != null) 'windowsOther': windowsOther,
      if (wslFree != null) 'wslFree': wslFree,
      if (other != null) 'other': other,
      if (diskName != null) 'diskName': diskName,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _DiskReadingImpl extends DiskReading {
  _DiskReadingImpl({
    required DateTime at,
    required List<_i5v0t31g.ProjectDisk> projects,
    int? ruddr,
    int? wslOther,
    int? windowsOther,
    int? wslFree,
    int? other,
    String? diskName,
  }) : super._(
         at: at,
         projects: projects,
         ruddr: ruddr,
         wslOther: wslOther,
         windowsOther: windowsOther,
         wslFree: wslFree,
         other: other,
         diskName: diskName,
       );

  /// Returns a shallow copy of this [DiskReading]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DiskReading copyWith({
    DateTime? at,
    List<_i5v0t31g.ProjectDisk>? projects,
    Object? ruddr = _Undefined,
    Object? wslOther = _Undefined,
    Object? windowsOther = _Undefined,
    Object? wslFree = _Undefined,
    Object? other = _Undefined,
    Object? diskName = _Undefined,
  }) {
    return DiskReading(
      at: at ?? this.at,
      projects: projects ?? this.projects.map((e0) => e0.copyWith()).toList(),
      ruddr: ruddr is int? ? ruddr : this.ruddr,
      wslOther: wslOther is int? ? wslOther : this.wslOther,
      windowsOther: windowsOther is int? ? windowsOther : this.windowsOther,
      wslFree: wslFree is int? ? wslFree : this.wslFree,
      other: other is int? ? other : this.other,
      diskName: diskName is String? ? diskName : this.diskName,
    );
  }
}
