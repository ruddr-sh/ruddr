/// The content types of a page's files (S93): the one mapping the app
/// serves a page with and the server pictures it with, so the picture shows
/// what the app shows. Apart from the client's main library, as it reads
/// `dart:io`'s [ContentType].
library;

import 'dart:io';

/// The content type of a page's file at [path], by its extension.
ContentType contentTypeOf(String path) {
  final dot = path.lastIndexOf('.');
  final extension = dot < 0 ? '' : path.substring(dot + 1).toLowerCase();
  return switch (extension) {
    'html' || 'htm' => ContentType.html,
    'css' => ContentType('text', 'css', charset: 'utf-8'),
    'js' || 'mjs' => ContentType('text', 'javascript', charset: 'utf-8'),
    'json' => ContentType.json,
    'svg' => ContentType('image', 'svg+xml'),
    'png' => ContentType('image', 'png'),
    'jpg' || 'jpeg' => ContentType('image', 'jpeg'),
    'gif' => ContentType('image', 'gif'),
    'webp' => ContentType('image', 'webp'),
    'ico' => ContentType('image', 'x-icon'),
    'woff' => ContentType('font', 'woff'),
    'woff2' => ContentType('font', 'woff2'),
    'ttf' => ContentType('font', 'ttf'),
    'otf' => ContentType('font', 'otf'),
    'mp4' || 'm4v' => ContentType('video', 'mp4'),
    'mov' => ContentType('video', 'quicktime'),
    'webm' => ContentType('video', 'webm'),
    'mp3' => ContentType('audio', 'mpeg'),
    'm4a' => ContentType('audio', 'mp4'),
    'wav' => ContentType('audio', 'wav'),
    'ogg' => ContentType('audio', 'ogg'),
    'txt' || 'md' => ContentType.text,
    _ => ContentType.binary,
  };
}
