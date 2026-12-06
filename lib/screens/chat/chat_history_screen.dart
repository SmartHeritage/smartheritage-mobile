import 'package:flutter/material.dart';

import '../../data/chat_repository.dart';
import '../../l10n/l10n.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';

/// Các cuộc trò chuyện cũ với trợ lý, mới nhất lên đầu. Chọn một cuộc thì
/// pop id phiên về màn chat để mở lại. Backend tự xoá phiên không dùng quá
/// 30 ngày.
class ChatHistoryScreen extends StatefulWidget {
  const ChatHistoryScreen({super.key, this.currentSessionId});

  /// Phiên đang mở ở màn chat (để tô icon) — xoá nó thì màn chat về cuộc trò
  /// chuyện mới ngay (`ChatConversation` nghe `ChatRepository.deletedSessions`).
  final String? currentSessionId;

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  final _repo = ChatRepository.instance;
  List<ChatSessionSummary>? _sessions;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final sessions = await _repo.sessions();
      if (!mounted) return;
      setState(() {
        // Phiên mở rồi chưa hỏi gì không đáng hiện.
        _sessions = [
          for (final s in sessions)
            if (s.messageCount > 0) s,
        ];
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _delete(ChatSessionSummary session) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.chatDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _repo.deleteSession(session.id);
      if (!mounted) return;
      setState(() => _sessions?.remove(session));
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sessions = _sessions;
    Widget body;
    if (sessions == null && _error == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (sessions == null) {
      body = _Message(
        icon: Icons.cloud_off_outlined,
        text: _error!,
        action: TextButton(onPressed: _load, child: Text(l10n.retry)),
      );
    } else if (sessions.isEmpty) {
      body = _Message(icon: Icons.forum_outlined, text: l10n.chatHistoryEmpty);
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: sessions.length,
          separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
          itemBuilder: (context, i) {
            final s = sessions[i];
            final title = s.title == null || s.title!.isEmpty
                ? l10n.chatUntitled
                : s.title!;
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.surfaceTint,
                child: Icon(
                  s.id == widget.currentSessionId
                      ? Icons.chat_bubble
                      : Icons.chat_bubble_outline,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(_dateLabel(s.lastMessageAt)),
              trailing: IconButton(
                tooltip: l10n.delete,
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(s),
              ),
              onTap: () => Navigator.of(context).pop(s.id),
            );
          },
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(l10n.chatHistory)),
      body: body,
    );
  }

  /// `24/09/2026 14:05` theo giờ máy.
  static String _dateLabel(DateTime? at) {
    final d = at?.toLocal();
    if (d == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: AppColors.accent),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}
