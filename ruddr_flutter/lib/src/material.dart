// Flutter's Material, which the app and its tests import from here alone
// (A379). Flutter 3.50 deprecates its own Material library for the
// standalone package:material_ui, whose types aren't the framework's: the
// packages the app draws with, flutter_markdown_plus, textf and
// shiki_flutter among them, still take their Theme and their Material from
// the framework's. So the app stays on it, and its one deprecation is
// this export's; the move to material_ui changes this file, a unit of its
// own.
// ignore: deprecated_member_use
export 'package:flutter/material.dart';
