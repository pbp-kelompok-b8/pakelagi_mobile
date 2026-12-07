import '../../core/api_session.dart';
import '../models/chat_models.dart';

/// Semua request chat. Hanya dua peserta percakapan yang bisa membaca dan
/// mengirim pesan; server membalas 404 untuk akun lain.
class ChatService {
  ChatService([ApiSession? session]) : session = session ?? ApiSession.instance;

  final ApiSession session;

  Future<List<Conversation>> fetchConversations() async {
    final data = await session.getJson('chats/');
    final json = data is Map ? data : const {};
    final results = json['results'] is List
        ? json['results'] as List
        : const [];
    return [for (final row in results) Conversation.fromJson(row)];
  }

  /// Buka percakapan dengan penjual listing (yang lama bila sudah ada).
  Future<Conversation> start(int listingId) async => Conversation.fromJson(
    await session.sendJson('POST', 'chats/', body: {'listing_id': listingId}),
  );

  /// Tanpa parameter: 30 pesan terbaru. [after]: pesan baru (polling).
  /// [before]: pesan yang lebih lama.
  Future<MessageBatch> fetchMessages(
    int conversationId, {
    int? after,
    int? before,
  }) async => MessageBatch.fromJson(
    await session.getJson(
      'chats/$conversationId/messages/',
      query: {
        if (after != null) 'after': '$after',
        if (before != null) 'before': '$before',
      },
    ),
  );

  Future<ChatMessage> send(int conversationId, String body) async =>
      ChatMessage.fromJson(
        await session.sendJson(
          'POST',
          'chats/$conversationId/messages/',
          body: {'body': body},
        ),
      );

  Future<void> markRead(int conversationId) async {
    await session.sendJson('POST', 'chats/$conversationId/read/');
  }

  Future<int> unreadCount() async {
    final data = await session.getJson('chats/unread/');
    final value = data is Map ? data['unread'] : null;
    return value is num ? value.toInt() : 0;
  }
}
