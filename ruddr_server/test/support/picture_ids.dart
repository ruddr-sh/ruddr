import 'package:ruddr_client/pictures.dart';

/// The id the server keeps a picture by that came [at], such as
/// `20261111T150000.000Z`, sent as [name] with [bytes]: when, its bytes' key
/// and its name (S795).
String pictureId(String at, String name, List<int> bytes) =>
    '$at-k${pictureKey(bytes)}-$name';
