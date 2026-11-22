import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/chat.dart';
import '../model/chat_map.dart';
import 'chat_models.dart';

/// Each chat's map (S119; scroll.md, *It measures the whole chat*), as its
/// model holds it (A131), which the store keeps current as the chat grows.
/// Null while it holds nothing, as a new chat's, and for a chat the store
/// holds no model of: its thread's scrollbar then measures what's read
/// alone.
final chatMapProvider = Provider.autoDispose.family<ChatMap?, ChatId>((
  ref,
  chat,
) {
  final map = ref.watch(chatModelProvider(chat).select((model) => model?.map));
  return map == null || map.stretches.isEmpty ? null : map;
});
