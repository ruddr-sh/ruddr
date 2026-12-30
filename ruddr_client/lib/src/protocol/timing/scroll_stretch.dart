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
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../timing/scrolled_view.dart' as _irdvxjrg;
import '../timing/sheet_over.dart' as _i503c3hg;

/// What a device's app counted of one stretch of scrolling (S965; A746), from
/// the finger, the wheel or a fling's start to its rest: how many of its
/// frames were late, and its longest ones. `devices.scrolled` tells a few. It
/// names no chat, project or word of yours.
abstract class ScrollStretch
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ScrollStretch._({
    required this.view,
    this.sheet,
    required this.refreshRate,
    required this.frames,
    required this.late,
    this.longestBuildMs,
    this.longestRasterMs,
    this.longestFrameMs,
    required this.took,
  });

  factory ScrollStretch({
    required _irdvxjrg.ScrolledView view,
    _i503c3hg.SheetOver? sheet,
    required double refreshRate,
    required int frames,
    required int late,
    double? longestBuildMs,
    double? longestRasterMs,
    double? longestFrameMs,
    required Duration took,
  }) = _ScrollStretchImpl;

  factory ScrollStretch.fromJson(Map<String, dynamic> jsonSerialization) {
    return ScrollStretch(
      view: _irdvxjrg.ScrolledView.fromJson(
        (jsonSerialization['view'] as String),
      ),
      sheet: jsonSerialization['sheet'] == null
          ? null
          : _i503c3hg.SheetOver.fromJson(
              (jsonSerialization['sheet'] as String),
            ),
      refreshRate: (jsonSerialization['refreshRate'] as num).toDouble(),
      frames: jsonSerialization['frames'] as int,
      late: jsonSerialization['late'] as int,
      longestBuildMs: (jsonSerialization['longestBuildMs'] as num?)?.toDouble(),
      longestRasterMs: (jsonSerialization['longestRasterMs'] as num?)
          ?.toDouble(),
      longestFrameMs: (jsonSerialization['longestFrameMs'] as num?)?.toDouble(),
      took: _isc.DurationJsonExtension.fromJson(jsonSerialization['took']),
    );
  }

  _irdvxjrg.ScrolledView view;

  /// Null for no sheet.
  _i503c3hg.SheetOver? sheet;

  /// The screen's own rate, in frames a second, which `late` goes by.
  double refreshRate;

  /// The frames drawn.
  int frames;

  /// How many of them were late: in the app's own views, one whose build
  /// ended more than a refresh after the screen's tick, or whose raster took
  /// more than one; in a page, one that came more than one and a half after
  /// the frame before it.
  int late;

  /// The longest build, in milliseconds. Null for a page, whose frames its
  /// web view builds and draws.
  double? longestBuildMs;

  /// The longest raster, in milliseconds. Null for a page.
  double? longestRasterMs;

  /// The longest frame, in milliseconds: from the screen's tick to its last
  /// pixel, which counts what held the app before its build too; in a page,
  /// the longest time between two of its frames.
  double? longestFrameMs;

  /// How long the stretch took.
  Duration took;

  /// Returns a shallow copy of this [ScrollStretch]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ScrollStretch copyWith({
    _irdvxjrg.ScrolledView? view,
    _i503c3hg.SheetOver? sheet,
    double? refreshRate,
    int? frames,
    int? late,
    double? longestBuildMs,
    double? longestRasterMs,
    double? longestFrameMs,
    Duration? took,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ScrollStretch',
      'view': view.toJson(),
      if (sheet != null) 'sheet': sheet?.toJson(),
      'refreshRate': refreshRate,
      'frames': frames,
      'late': late,
      if (longestBuildMs != null) 'longestBuildMs': longestBuildMs,
      if (longestRasterMs != null) 'longestRasterMs': longestRasterMs,
      if (longestFrameMs != null) 'longestFrameMs': longestFrameMs,
      'took': took.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ScrollStretch',
      'view': view.toJson(),
      if (sheet != null) 'sheet': sheet?.toJson(),
      'refreshRate': refreshRate,
      'frames': frames,
      'late': late,
      if (longestBuildMs != null) 'longestBuildMs': longestBuildMs,
      if (longestRasterMs != null) 'longestRasterMs': longestRasterMs,
      if (longestFrameMs != null) 'longestFrameMs': longestFrameMs,
      'took': took.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ScrollStretchImpl extends ScrollStretch {
  _ScrollStretchImpl({
    required _irdvxjrg.ScrolledView view,
    _i503c3hg.SheetOver? sheet,
    required double refreshRate,
    required int frames,
    required int late,
    double? longestBuildMs,
    double? longestRasterMs,
    double? longestFrameMs,
    required Duration took,
  }) : super._(
         view: view,
         sheet: sheet,
         refreshRate: refreshRate,
         frames: frames,
         late: late,
         longestBuildMs: longestBuildMs,
         longestRasterMs: longestRasterMs,
         longestFrameMs: longestFrameMs,
         took: took,
       );

  /// Returns a shallow copy of this [ScrollStretch]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ScrollStretch copyWith({
    _irdvxjrg.ScrolledView? view,
    Object? sheet = _Undefined,
    double? refreshRate,
    int? frames,
    int? late,
    Object? longestBuildMs = _Undefined,
    Object? longestRasterMs = _Undefined,
    Object? longestFrameMs = _Undefined,
    Duration? took,
  }) {
    return ScrollStretch(
      view: view ?? this.view,
      sheet: sheet is _i503c3hg.SheetOver? ? sheet : this.sheet,
      refreshRate: refreshRate ?? this.refreshRate,
      frames: frames ?? this.frames,
      late: late ?? this.late,
      longestBuildMs: longestBuildMs is double?
          ? longestBuildMs
          : this.longestBuildMs,
      longestRasterMs: longestRasterMs is double?
          ? longestRasterMs
          : this.longestRasterMs,
      longestFrameMs: longestFrameMs is double?
          ? longestFrameMs
          : this.longestFrameMs,
      took: took ?? this.took,
    );
  }
}
