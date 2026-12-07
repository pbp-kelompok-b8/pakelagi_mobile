import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../listings/utils/format.dart';
import '../../listings/widgets/listing_image.dart';
import '../../listings/widgets/listing_style.dart';
import '../models/chat_models.dart';
import '../services/chat_service.dart';
import 'chat_page.dart';

/// Daftar percakapan dengan pesan terakhir dan jumlah belum dibaca.
class ChatListPage extends StatefulWidget {
  const ChatListPage({super.key, required this.service});

  final ChatService service;

  @override
  State<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends State<ChatListPage> {
  late Future<List<Conversation>> _future = widget.service.fetchConversations();

  Future<void> _reload() async {
    setState(() => _future = widget.service.fetchConversations());
    await _future.then((_) {}, onError: (_) {});
  }

  Future<void> _open(Conversation conversation) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatPage(
          service: widget.service,
          conversationId: conversation.id,
          title: '${conversation.otherName} · ${conversation.listingTitle}',
        ),
      ),
    );
    if (mounted) await _reload(); // jumlah belum dibaca berubah
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Chat'),
      backgroundColor: const Color(0xFFFBF8F3),
      surfaceTintColor: Colors.transparent,
    ),
    body: FutureBuilder<List<Conversation>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final Widget content;
        if (snapshot.hasError) {
          final error = snapshot.error;
          content = ListingMessage(
            icon: Icons.wifi_off_rounded,
            title: 'Chat gagal dimuat',
            message: error is ApiException
                ? error.message
                : 'Terjadi kesalahan.',
            actionLabel: 'Coba lagi',
            onAction: _reload,
          );
        } else if (snapshot.data!.isEmpty) {
          content = const ListingMessage(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Belum ada chat',
            message: 'Mulai chat dari tombol "Chat penjual" di detail listing.',
          );
        } else {
          final rows = snapshot.data!;
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView.separated(
              itemCount: rows.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) => _row(rows[index]),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(children: [content]),
        );
      },
    ),
  );

  Widget _row(Conversation c) => ListTile(
    onTap: () => _open(c),
    leading: SizedBox.square(
      dimension: 48,
      child: ListingImage(url: c.listingImageUrl, radius: 10),
    ),
    title: Text(
      c.otherName,
      style: TextStyle(
        fontWeight: c.unreadCount > 0 ? FontWeight.w800 : FontWeight.w600,
      ),
    ),
    subtitle: Text(
      '${c.listingTitle} · ${formatRupiah(c.listingPrice)}\n'
      '${c.lastMessage ?? 'Belum ada pesan'}',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
    isThreeLine: true,
    trailing: c.unreadCount > 0
        ? Badge(
            label: Text('${c.unreadCount}'),
            backgroundColor: ListingColors.brand,
          )
        : null,
  );
}
