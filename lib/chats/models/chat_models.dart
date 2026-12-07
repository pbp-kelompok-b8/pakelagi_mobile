/// Model chat pembeli–penjual (`/api/v1/chats/`).
library;

int _toInt(Object? value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;

String _toText(Object? value) => value?.toString() ?? '';

DateTime? _toDate(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;

Map _map(Object? value) => value is Map ? value : const {};

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.body,
    this.createdAt,
    this.readAt,
  });

  factory ChatMessage.fromJson(Object? raw) {
    final json = _map(raw);
    return ChatMessage(
      id: _toInt(json['id']),
      senderId: _toInt(json['sender_id']),
      // Teks biasa: ditampilkan dengan widget Text, tidak pernah sebagai HTML.
      body: _toText(json['body']),
      createdAt: _toDate(json['created_at']),
      readAt: _toDate(json['read_at']),
    );
  }

  final int id;
  final int senderId;
  final String body;
  final DateTime? createdAt;
  final DateTime? readAt;
}

class Conversation {
  const Conversation({
    required this.id,
    required this.isBuyer,
    required this.listingId,
    required this.listingTitle,
    required this.listingImageUrl,
    required this.listingPrice,
    required this.otherName,
    required this.unreadCount,
    this.lastMessage,
  });

  factory Conversation.fromJson(Object? raw) {
    final json = _map(raw);
    final listing = _map(json['listing']);
    final last = json['last_message'];
    return Conversation(
      id: _toInt(json['id']),
      isBuyer: json['role'] == 'buyer',
      listingId: _toInt(listing['id']),
      listingTitle: _toText(listing['title']),
      listingImageUrl: _toText(listing['image_url']),
      listingPrice: _toInt(listing['price']),
      otherName: _toText(_map(json['other'])['display_name']),
      unreadCount: _toInt(json['unread_count']),
      lastMessage: last is Map ? _toText(last['body']) : null,
    );
  }

  final int id;
  final bool isBuyer;
  final int listingId;
  final String listingTitle;
  final String listingImageUrl;
  final int listingPrice;
  final String otherName;
  final int unreadCount;
  final String? lastMessage;
}

/// Hasil `GET chats/<id>/messages/`.
class MessageBatch {
  const MessageBatch({required this.messages, required this.hasMore});

  factory MessageBatch.fromJson(Object? raw) {
    final json = _map(raw);
    final results = json['results'] is List
        ? json['results'] as List
        : const [];
    return MessageBatch(
      messages: [for (final row in results) ChatMessage.fromJson(row)],
      hasMore: json['has_more'] == true,
    );
  }

  /// Urut lama → baru.
  final List<ChatMessage> messages;
  final bool hasMore;
}
