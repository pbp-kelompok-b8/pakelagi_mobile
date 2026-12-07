import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../listings/widgets/listing_style.dart';
import '../models/chat_models.dart';
import '../services/chat_service.dart';

/// Satu percakapan. Pesan baru diambil dengan polling berkala
/// (`GET messages/?after=<id terakhir>`), jadi tidak butuh WebSocket.
class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.service,
    required this.conversationId,
    required this.title,
    this.pollInterval = const Duration(seconds: 5),
  });

  final ChatService service;
  final int conversationId;
  final String title;
  final Duration pollInterval;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _messages = [];
  Timer? _poller;
  bool _loading = true;
  bool _hasOlder = false;
  bool _sending = false;
  ApiException? _error;

  int? get _myId => widget.service.session.account?.id;

  @override
  void initState() {
    super.initState();
    _loadLatest();
    _poller = Timer.periodic(widget.pollInterval, (_) => _poll());
  }

  @override
  void dispose() {
    _poller?.cancel(); // polling berhenti saat halaman ditutup
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadLatest() async {
    try {
      final batch = await widget.service.fetchMessages(widget.conversationId);
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(batch.messages);
        _hasOlder = batch.hasMore;
        _loading = false;
        _error = null;
      });
      _markRead();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _poll() async {
    if (_loading || _error != null) return;
    final lastId = _messages.isEmpty ? 0 : _messages.last.id;
    try {
      final batch = await widget.service.fetchMessages(
        widget.conversationId,
        after: lastId,
      );
      if (!mounted || batch.messages.isEmpty) return;
      _append(batch.messages);
      _markRead();
    } on ApiException {
      // Polling diam-diam; dicoba lagi pada putaran berikutnya.
    }
  }

  Future<void> _loadOlder() async {
    if (_messages.isEmpty) return;
    try {
      final batch = await widget.service.fetchMessages(
        widget.conversationId,
        before: _messages.first.id,
      );
      if (!mounted) return;
      setState(() {
        _messages.insertAll(0, batch.messages);
        _hasOlder = batch.hasMore;
      });
    } on ApiException catch (e) {
      if (mounted) _toast(e.message);
    }
  }

  void _append(List<ChatMessage> incoming) {
    final known = {for (final m in _messages) m.id};
    setState(
      () => _messages.addAll(incoming.where((m) => !known.contains(m.id))),
    );
  }

  Future<void> _markRead() async {
    try {
      await widget.service.markRead(widget.conversationId);
    } on ApiException {
      // Tidak penting bagi pengguna; dicoba lagi saat ada pesan baru.
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final message = await widget.service.send(widget.conversationId, text);
      if (!mounted) return;
      _input.clear();
      _append([message]);
    } on ApiException catch (e) {
      if (mounted) _toast(e.fieldError('body') ?? e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        backgroundColor: const Color(0xFFFBF8F3),
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _body()),
            _composer(),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return ListingMessage(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'Chat gagal dimuat',
        message: _error!.message,
        actionLabel: 'Coba lagi',
        onAction: () {
          setState(() => _loading = true);
          _loadLatest();
        },
      );
    }
    if (_messages.isEmpty) {
      return const ListingMessage(
        icon: Icons.waving_hand_outlined,
        title: 'Mulai percakapan',
        message:
            'Tanyakan kondisi atau ukuran barang. Jangan bagikan data '
            'pribadi yang tidak perlu.',
      );
    }
    // reverse: pesan terbaru selalu di bawah tanpa perlu menggulir manual.
    final items = _messages.reversed.toList();
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.all(16),
      itemCount: items.length + (_hasOlder ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == items.length) {
          return Center(
            child: TextButton(
              onPressed: _loadOlder,
              child: const Text('Muat pesan lama'),
            ),
          );
        }
        final message = items[index];
        return _bubble(message, mine: message.senderId == _myId);
      },
    );
  }

  Widget _bubble(ChatMessage message, {required bool mine}) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      constraints: const BoxConstraints(maxWidth: 280),
      decoration: BoxDecoration(
        color: mine ? ListingColors.ink : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: mine ? null : Border.all(color: ListingColors.border),
      ),
      // Text biasa: isi pesan tidak pernah ditafsirkan sebagai HTML/markdown.
      child: Text(
        message.body,
        style: TextStyle(color: mine ? Colors.white : ListingColors.ink),
      ),
    ),
  );

  Widget _composer() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 6, 8, 10),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _input,
            maxLength: 1000,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _send(),
            decoration: const InputDecoration(
              hintText: 'Tulis pesan',
              counterText: '',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Kirim',
          onPressed: _sending ? null : _send,
          icon: const Icon(Icons.send_rounded),
        ),
      ],
    ),
  );
}
