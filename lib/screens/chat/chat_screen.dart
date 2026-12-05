import 'package:flutter/material.dart';

import '../../data/artifact_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/mock_data.dart';
import '../../data/news_repository.dart';
import '../../l10n/l10n.dart';
import '../../services/api_client.dart';
import '../../state/auth_state.dart';
import '../../state/chat_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/assistant_icon.dart';
import '../artifact/artifact_detail_screen.dart';
import '../news/news_detail_screen.dart';
import 'chat_history_screen.dart';

/// Mở màn chat với trợ lý ảo. Backend chỉ cho tài khoản đã đăng nhập hỏi
/// (`/chat/*` đều cần token) nên khách phải đăng nhập trước.
///
/// [artifact] khi mở từ trang hiện vật: trợ lý biết khách đang hỏi về hiện
/// vật nào, gợi ý câu hỏi cũng theo hiện vật.
Future<void> openChat(BuildContext context, {Artifact? artifact}) async {
  final navigator = Navigator.of(context);
  if (!await AuthController.ensureLoggedIn(context)) return;
  navigator.push(
    MaterialPageRoute<void>(builder: (_) => ChatScreen(artifact: artifact)),
  );
}

/// Hỏi đáp với trợ lý ảo (chatbot RAG của backend): câu trả lời chảy dần từng
/// chữ, số `[n]` trong câu là nguồn trích dẫn bấm được, 👍/👎 từng câu.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    this.artifact,
    this.conversation,
    this.embedded = false,
  });

  final Artifact? artifact;

  /// Làm tab trên thanh điều hướng V2 (thay tab Danh sách nghe, 2026-12-01)
  /// thay vì trang mở chồng: khách thấy lời mời đăng nhập ngay trong tab, đổi
  /// tài khoản thì bắt đầu cuộc trò chuyện mới, ô nhập né thanh điều hướng.
  final bool embedded;

  /// Cho widget test truyền bản chạy trên repository giả.
  final ChatConversation? conversation;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final ChatConversation _chat =
      widget.conversation ?? ChatConversation(artifactId: widget.artifact?.id);
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _auth = AuthController.instance;

  /// Tài khoản của cuộc trò chuyện đang hiện (chỉ dùng khi là tab).
  String? _userId;

  @override
  void initState() {
    super.initState();
    if (!widget.embedded) {
      _chat.loadConfig();
      return;
    }
    // Tab sống suốt đời app: `/chat/*` cần đăng nhập nên chỉ tải khi có tài
    // khoản, và nghe đăng nhập/đăng xuất để không lộ cuộc trò chuyện của
    // người trước.
    _auth.addListener(_onAuthChanged);
    _onAuthChanged();
  }

  void _onAuthChanged() {
    final id = _auth.isLoggedIn ? _auth.user?.id : null;
    if (id == _userId) return;
    _userId = id;
    _chat.reset();
    _input.clear();
    if (id != null) _chat.loadConfig();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    if (widget.embedded) _auth.removeListener(_onAuthChanged);
    _chat.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? text]) async {
    final content = (text ?? _input.text).trim();
    if (content.isEmpty || _chat.isAnswering) return;
    _input.clear();
    // Danh sách đảo ngược: 0 là đáy. Đang cuộn đọc câu cũ thì kéo về câu mới.
    if (_scroll.hasClients && _scroll.offset > 0) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
    final error = await _chat.send(content);
    if (error == null || !mounted) return;
    // Không hỏi được: trả lại chữ để khách khỏi gõ lại.
    if (_input.text.isEmpty) _input.text = content;
    _snack(error);
  }

  Future<void> _retry() async {
    final error = await _chat.retry();
    if (error != null && mounted) _snack(error);
  }

  Future<void> _rate(ChatMessage message, int rating) async {
    // Nút được tô đậm là đủ báo đã nhận — snackbar cảm ơn sẽ che ô nhập.
    final error = await _chat.rate(message, rating);
    if (error != null && mounted) _snack(error);
  }

  Future<void> _openHistory() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ChatHistoryScreen(currentSessionId: _chat.sessionId),
      ),
    );
    if (id == null || !mounted) return;
    try {
      await _chat.openSession(id);
    } on ApiException {
      if (mounted) _snack(context.l10n.chatLoadFailed);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _chat,
      builder: (context, _) => Scaffold(
        // Trong tab, Scaffold của khung app đã co thân trang khi bàn phím mở —
        // co thêm lần nữa ở đây thì ô nhập bị đẩy lên gấp đôi.
        resizeToAvoidBottomInset: !widget.embedded,
        appBar: _buildAppBar(context),
        body: widget.embedded && _userId == null
            ? const _LoginPrompt()
            : Column(
                children: [
                  if (_chat.isDisabled) _DisabledBanner(),
                  Expanded(child: _buildMessages(context)),
                  _Composer(
                    controller: _input,
                    enabled: !_chat.isDisabled,
                    isAnswering: _chat.isAnswering,
                    onSend: _send,
                    onStop: _chat.stop,
                  ),
                ],
              ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final l10n = context.l10n;
    final name = _chat.config?.assistantName;
    final artifact = widget.artifact;
    return AppBar(
      // Tab không có nút ← nên chừa lề trái như AppBar thường.
      titleSpacing: widget.embedded ? NavigationToolbar.kMiddleSpacing : 0,
      title: Row(
        children: [
          const _AssistantAvatar(size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name == null || name.isEmpty ? l10n.chatTitle : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  artifact == null
                      ? l10n.chatSubtitle
                      : l10n.chatAboutArtifact(artifact.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        if (!widget.embedded || _userId != null) ...[
          IconButton(
            tooltip: l10n.chatHistory,
            icon: const Icon(Icons.history),
            onPressed: _openHistory,
          ),
          IconButton(
            tooltip: l10n.chatNewConversation,
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: _chat.messages.isEmpty ? null : _chat.reset,
          ),
        ],
      ],
    );
  }

  Widget _buildMessages(BuildContext context) {
    if (_chat.isLoadingHistory) {
      return const Center(child: CircularProgressIndicator());
    }
    final messages = _chat.messages;
    final last = messages.isEmpty ? null : messages.last;
    // Đảo ngược: tin mới nhất ở đáy, chữ chảy thêm thì danh sách vẫn bám đáy
    // mà không phải tự cuộn. Phần tử cuối (trên cùng) là lời chào.
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      itemCount: messages.length + 1,
      itemBuilder: (context, i) {
        if (i == messages.length) {
          return _Intro(
            greeting: _chat.config?.greeting,
            suggestions: messages.isEmpty && !_chat.isDisabled
                ? _suggestions(context)
                : const [],
            onSuggestion: _send,
          );
        }
        final message = messages[messages.length - 1 - i];
        if (message.isUser) return _UserBubble(message: message);
        return _AnswerBubble(
          message: message,
          // Chỉ câu cuối mới hỏi lại được — câu cũ hỏng thì khách tự hỏi tiếp.
          onRetry: identical(message, last) && !_chat.isAnswering
              ? _retry
              : null,
          onRate: (rating) => _rate(message, rating),
          onSource: (source) => _showSource(context, source),
        );
      },
    );
  }

  List<String> _suggestions(BuildContext context) {
    final l10n = context.l10n;
    return widget.artifact == null
        ? [
            l10n.chatSuggestHighlights,
            l10n.chatSuggestHours,
            l10n.chatSuggestTicket,
          ]
        : [l10n.chatSuggestArtifactHistory, l10n.chatSuggestArtifactFact];
  }
}

/// Bảng chi tiết một nguồn trích dẫn: loại, tên, đoạn trích, và nút mở trang
/// tương ứng trong app nếu có (hiện vật, bài viết).
Future<void> _showSource(BuildContext context, ChatSource source) {
  final l10n = context.l10n;
  final open = _sourceTarget(source);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _CitationBadge(number: source.id),
                const SizedBox(width: 8),
                Text(
                  _sourceTypeLabel(l10n, source.sourceType),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              source.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            if (source.snippet.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                source.snippet,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            if (open != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    open.$2(context);
                  },
                  child: Text(open.$1(l10n)),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Nhãn nút + cách mở trang của nguồn trong app. `null` khi app không có
/// trang tương ứng (FAQ, tài liệu, khu vực) hoặc chưa tải được nội dung đó —
/// bài viết chỉ tìm được trong các bài đã tải ở trang chủ vì backend mở bài
/// theo slug, còn nguồn chỉ có id.
(String Function(AppLocalizations), void Function(BuildContext))? _sourceTarget(
  ChatSource source,
) {
  final link = source.link;
  if (link == null) return null;
  final (kind, id) = link;
  if (kind == 'artifact') {
    for (final a in ArtifactRepository.instance.artifacts) {
      if (a.id == id) {
        return ((l) => l.chatOpenArtifact, (c) => openArtifactDetail(c, a));
      }
    }
  } else if (kind == 'blog') {
    for (final item in NewsRepository.instance.items) {
      if (item.id == id) {
        return (
          (l) => l.chatOpenNews,
          (c) => Navigator.of(c).push(
            MaterialPageRoute(builder: (_) => NewsDetailScreen(item: item)),
          ),
        );
      }
    }
  }
  return null;
}

String _sourceTypeLabel(AppLocalizations l10n, String type) => switch (type) {
  'ARTIFACT' => l10n.chatSourceArtifact,
  'ATTRACTION' => l10n.chatSourceAttraction,
  'TOURISM_AREA' => l10n.chatSourceArea,
  'BLOG' => l10n.chatSourceBlog,
  'FAQ' => l10n.chatSourceFaq,
  _ => l10n.chatSourceDocument,
};

class _AssistantAvatar extends StatelessWidget {
  const _AssistantAvatar({this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [AppColors.primaryLight, AppColors.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: AssistantIcon(color: Colors.white, size: size * 0.62),
    );
  }
}

/// Khách mở tab trợ lý: backend chỉ trả lời tài khoản đã đăng nhập.
class _LoginPrompt extends StatelessWidget {
  const _LoginPrompt();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          32,
          0,
          32,
          MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.surfaceTint,
                shape: BoxShape.circle,
              ),
              child: const AssistantIcon(size: 48, color: AppColors.accent),
            ),
            const SizedBox(height: 18),
            Text(
              l10n.chatLoginTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.chatLoginMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => AuthController.ensureLoggedIn(context),
                icon: const Icon(Icons.login, size: 20),
                label: Text(l10n.loginOrRegister),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DisabledBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surfaceTint,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.l10n.chatUnavailable,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lời chào ở đầu cuộc trò chuyện + gợi ý câu hỏi khi chưa hỏi gì.
class _Intro extends StatelessWidget {
  const _Intro({
    required this.greeting,
    required this.suggestions,
    required this.onSuggestion,
  });

  final String? greeting;
  final List<String> suggestions;
  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) {
    final text = greeting == null || greeting!.isEmpty
        ? context.l10n.chatDefaultGreeting
        : greeting!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AssistantRow(
            child: _BubbleBox(child: Text(text, style: _answerStyle)),
          ),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in suggestions)
                    ActionChip(
                      label: Text(s),
                      labelStyle: const TextStyle(
                        fontSize: 13,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.divider),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      onPressed: () => onSuggestion(s),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

const _answerStyle = TextStyle(
  fontSize: 15,
  height: 1.45,
  color: AppColors.textPrimary,
);

/// Avatar trợ lý bên trái + nội dung, dùng cho lời chào và câu trả lời.
class _AssistantRow extends StatelessWidget {
  const _AssistantRow({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: _AssistantAvatar(),
        ),
        const SizedBox(width: 8),
        Flexible(child: child),
      ],
    );
  }
}

class _BubbleBox extends StatelessWidget {
  const _BubbleBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(4),
          topRight: Radius.circular(18),
          bottomLeft: Radius.circular(18),
          bottomRight: Radius.circular(18),
        ),
      ),
      child: child,
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 48, bottom: 12),
      child: Align(
        alignment: Alignment.centerRight,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(4),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(18),
            ),
          ),
          child: Text(
            message.content,
            style: const TextStyle(
              fontSize: 15,
              height: 1.4,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _AnswerBubble extends StatelessWidget {
  const _AnswerBubble({
    required this.message,
    required this.onRetry,
    required this.onRate,
    required this.onSource,
  });

  final ChatMessage message;
  final VoidCallback? onRetry;
  final ValueChanged<int> onRate;
  final ValueChanged<ChatSource> onSource;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final status = message.status;
    final streaming = status == ChatAnswerStatus.streaming;
    final cited = citedSourceNumbers(
      message.content,
    ).map(message.sourceNumber).whereType<ChatSource>().toList();
    final canRate =
        !streaming &&
        message.id.isNotEmpty &&
        message.content.isNotEmpty &&
        (status == ChatAnswerStatus.completed ||
            status == ChatAnswerStatus.degraded ||
            status == ChatAnswerStatus.noAnswer);

    return Padding(
      padding: const EdgeInsets.only(right: 24, bottom: 16),
      child: _AssistantRow(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BubbleBox(
              child: streaming && message.content.isEmpty
                  ? Semantics(
                      label: l10n.chatTyping,
                      child: const _TypingDots(),
                    )
                  : Text.rich(
                      TextSpan(children: answerSpans(message, onSource)),
                      style: _answerStyle,
                    ),
            ),
            if (cited.isNotEmpty && !streaming) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in cited)
                    _SourceChip(source: s, onTap: () => onSource(s)),
                ],
              ),
            ],
            if (status == ChatAnswerStatus.failed)
              _StatusLine(
                icon: Icons.error_outline,
                color: AppColors.danger,
                text: l10n.chatAnswerFailed,
                action: onRetry == null
                    ? null
                    : TextButton(
                        onPressed: onRetry,
                        child: Text(l10n.chatAskAgain),
                      ),
              )
            else if (status == ChatAnswerStatus.cancelled)
              _StatusLine(
                icon: Icons.stop_circle_outlined,
                color: AppColors.textSecondary,
                text: l10n.chatStopped,
              ),
            if (canRate)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RateButton(
                    icon: message.feedback == 1
                        ? Icons.thumb_up
                        : Icons.thumb_up_outlined,
                    tooltip: l10n.chatHelpful,
                    selected: message.feedback == 1,
                    onTap: () => onRate(1),
                  ),
                  _RateButton(
                    icon: message.feedback == -1
                        ? Icons.thumb_down
                        : Icons.thumb_down_outlined,
                    tooltip: l10n.chatNotHelpful,
                    selected: message.feedback == -1,
                    onTap: () => onRate(-1),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.icon,
    required this.color,
    required this.text,
    this.action,
  });

  final IconData icon;
  final Color color;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(text, style: TextStyle(fontSize: 12, color: color)),
          ),
          ?action,
        ],
      ),
    );
  }
}

class _RateButton extends StatelessWidget {
  const _RateButton({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      iconSize: 18,
      color: selected ? AppColors.primary : AppColors.textSecondary,
      icon: Icon(icon),
      onPressed: onTap,
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({required this.source, required this.onTap});

  final ChatSource source;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 240),
        padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CitationBadge(number: source.id),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                source.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Số nguồn trong vòng tròn nhỏ — dùng trong chữ, ở chip nguồn và bảng nguồn.
class _CitationBadge extends StatelessWidget {
  const _CitationBadge({required this.number});

  final int number;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        '$number',
        style: const TextStyle(
          fontSize: 11,
          height: 1,
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

/// Các số `[n]` (cả `[1, 2]`) xuất hiện trong câu trả lời, theo thứ tự gặp,
/// không lặp.
@visibleForTesting
List<int> citedSourceNumbers(String text) {
  final seen = <int>{};
  for (final m in _citation.allMatches(text)) {
    for (final part in m.group(1)!.split(',')) {
      final n = int.tryParse(part.trim());
      if (n != null) seen.add(n);
    }
  }
  return seen.toList();
}

final _citation = RegExp(r'\[(\d+(?:\s*,\s*\d+)*)\]');
final _inline = RegExp(r'\*\*(.+?)\*\*|\[(\d+(?:\s*,\s*\d+)*)\]');

/// Chữ câu trả lời thành span: backend gửi chữ thuần hoặc Markdown đơn giản
/// (đã tắt HTML) — chỉ đọc **đậm**, gạch đầu dòng, tiêu đề `#`; `[n]` thành
/// số nguồn bấm được. Số trỏ tới nguồn không có thì bỏ, khỏi lộ `[7]` trơ.
@visibleForTesting
List<InlineSpan> answerSpans(
  ChatMessage message,
  ValueChanged<ChatSource> onSource,
) {
  final spans = <InlineSpan>[];
  final lines = message.content.split('\n');
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    var heading = false;
    final h = RegExp(r'^\s*#{1,6}\s+').firstMatch(line);
    if (h != null) {
      line = line.substring(h.end);
      heading = true;
    }
    line = line.replaceFirstMapped(
      RegExp(r'^(\s*)[-*]\s+'),
      (m) => '${m.group(1)}• ',
    );
    final style = heading ? const TextStyle(fontWeight: FontWeight.w700) : null;
    var start = 0;
    for (final m in _inline.allMatches(line)) {
      if (m.start > start) {
        spans.add(TextSpan(text: line.substring(start, m.start), style: style));
      }
      if (m.group(1) != null) {
        spans.add(
          TextSpan(
            text: m.group(1),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        );
      } else {
        for (final part in m.group(2)!.split(',')) {
          final source = message.sourceNumber(int.tryParse(part.trim()) ?? -1);
          if (source == null) continue;
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: GestureDetector(
                  onTap: () => onSource(source),
                  child: Semantics(
                    button: true,
                    label: source.title,
                    child: _CitationBadge(number: source.id),
                  ),
                ),
              ),
            ),
          );
        }
      }
      start = m.end;
    }
    if (start < line.length) {
      spans.add(TextSpan(text: line.substring(start), style: style));
    }
    if (i < lines.length - 1) spans.add(const TextSpan(text: '\n'));
  }
  return spans;
}

/// Ba chấm nhấp nháy khi trợ lý chưa trả chữ nào.
class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 21,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Opacity(
                  // Mỗi chấm lệch pha 1/3 vòng.
                  opacity:
                      0.3 +
                      0.7 *
                          (1 -
                              ((_controller.value * 3 - i) % 3 - 0.5)
                                  .abs()
                                  .clamp(0, 1)),
                  child: const CircleAvatar(
                    radius: 3.5,
                    backgroundColor: AppColors.primary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.enabled,
    required this.isAnswering,
    required this.onSend,
    required this.onStop,
  });

  final TextEditingController controller;
  final bool enabled;
  final bool isAnswering;
  final ValueChanged<String?> onSend;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: enabled,
                  minLines: 1,
                  maxLines: 5,
                  // Backend nhận tối đa 2000 ký tự.
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend(null),
                  decoration: InputDecoration(
                    hintText: l10n.chatInputHint,
                    counterText: '',
                    filled: true,
                    fillColor: AppColors.surfaceTint,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (isAnswering)
                IconButton.filled(
                  tooltip: l10n.chatStop,
                  onPressed: onStop,
                  icon: const Icon(Icons.stop_rounded),
                )
              else
                ValueListenableBuilder(
                  valueListenable: controller,
                  builder: (context, value, _) => IconButton.filled(
                    tooltip: l10n.chatSend,
                    onPressed: enabled && value.text.trim().isNotEmpty
                        ? () => onSend(null)
                        : null,
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
