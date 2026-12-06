import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/chat_repository.dart';
import '../l10n/l10n.dart';
import '../services/api_client.dart';
import 'language_state.dart';

/// Một cuộc trò chuyện với trợ lý trên màn chat: tin nhắn, câu đang trả lời,
/// nút Dừng, 👍/👎. Mỗi màn chat giữ một bản, không dùng chung.
///
/// Phiên trên backend chỉ được mở khi khách gửi câu đầu tiên — mở màn chat
/// rồi thoát ra không để lại phiên rỗng trong lịch sử.
class ChatConversation extends ChangeNotifier {
  ChatConversation({ChatRepository? repository, this.artifactId})
    : _repo = repository ?? ChatRepository.instance {
    // Lịch sử mở từ màn này hay màn chat khác (tab, trang hiện vật) đều báo ở
    // đây — trước đây xoá xong vẫn thấy nguyên cuộc cũ tới khi bấm cuộc mới.
    _deletedSub = _repo.deletedSessions.listen((id) {
      if (id == _sessionId) reset();
    });
  }

  late final StreamSubscription<String> _deletedSub;

  final ChatRepository _repo;

  /// Hiện vật khách đang xem khi mở chat (từ trang chi tiết) — gửi kèm để trợ
  /// lý hiểu "hiện vật này".
  final String? artifactId;

  ChatConfig? _config;
  bool _loadingConfig = false;
  String? _sessionId;
  bool _loadingHistory = false;
  final List<ChatMessage> _messages = [];
  Completer<void>? _abort;
  String? _lastQuestion;
  bool _disposed = false;

  ChatConfig? get config => _config;
  bool get isLoadingConfig => _loadingConfig;
  bool get isLoadingHistory => _loadingHistory;
  String? get sessionId => _sessionId;
  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get isAnswering => _abort != null;

  /// Backend báo tắt chatbot (`enabled: false`) — khoá ô nhập. Chưa tải được
  /// cấu hình thì vẫn cho hỏi: lỗi thật sẽ hiện khi gửi.
  bool get isDisabled => _config?.enabled == false;

  String get _language => LanguageController.instance.code;

  /// Tên trợ lý + câu chào. Lỗi thì màn chat dùng tên/câu chào mặc định.
  Future<void> loadConfig() async {
    _loadingConfig = true;
    _notify();
    try {
      _config = await _repo.config(_language);
    } on ApiException {
      // Giữ null: màn chat tự dùng chữ mặc định.
    } finally {
      _loadingConfig = false;
      _notify();
    }
  }

  /// Mở lại một cuộc trò chuyện cũ.
  Future<void> openSession(String id) async {
    stop();
    _sessionId = id;
    _messages.clear();
    _loadingHistory = true;
    _notify();
    try {
      _messages.addAll(await _repo.messages(id));
    } finally {
      _loadingHistory = false;
      _notify();
    }
  }

  /// Bắt đầu cuộc trò chuyện mới (phiên mới mở ở câu hỏi kế tiếp).
  void reset() {
    stop();
    _sessionId = null;
    _messages.clear();
    _notify();
  }

  /// Gửi câu hỏi. Trả `null` khi backend đã nhận (câu trả lời chảy dần vào
  /// [messages]); bị từ chối trước khi trả lời thì trả câu báo lỗi để màn
  /// chat hiện snackbar và trả chữ lại ô nhập — hai bong bóng vừa thêm bị gỡ.
  Future<String?> send(String text) async {
    final content = text.trim();
    if (content.isEmpty || isAnswering) return null;
    _lastQuestion = content;
    final question = ChatMessage(id: '', role: ChatRole.user, content: content);
    final answer = ChatMessage(
      id: '',
      role: ChatRole.assistant,
      content: '',
      status: ChatAnswerStatus.streaming,
    );
    _messages.addAll([question, answer]);
    final abort = _abort = Completer<void>();
    _notify();

    Stream<ChatStreamEvent> events;
    try {
      events = await _start(content, abort.future);
    } on ApiException catch (e) {
      _messages
        ..remove(question)
        ..remove(answer);
      _abort = null;
      _notify();
      return _refusal(e);
    } on http.RequestAbortedException {
      _messages
        ..remove(question)
        ..remove(answer);
      _abort = null;
      _notify();
      return null;
    }

    unawaited(_consume(events, question, answer, abort));
    return null;
  }

  /// Mở phiên nếu chưa có rồi hỏi. Phiên đã bị xoá (backend tự xoá phiên cũ
  /// sau 30 ngày, hoặc khách xoá ở màn lịch sử) thì 404 → mở phiên mới, hỏi lại.
  Future<Stream<ChatStreamEvent>> _start(
    String content,
    Future<void> abort,
  ) async {
    final reused = _sessionId != null;
    _sessionId ??= await _repo.createSession(
      language: _language,
      artifactId: artifactId,
    );
    try {
      return await _open(content, abort);
    } on ApiException catch (e) {
      if (!reused || e.statusCode != 404) rethrow;
      _sessionId = await _repo.createSession(
        language: _language,
        artifactId: artifactId,
      );
      return _open(content, abort);
    }
  }

  /// Đọc sự kiện đầu tiên ngay để lỗi trước khi stream (JSON thường) ném ra
  /// ở [send] chứ không lẫn vào luồng.
  Future<Stream<ChatStreamEvent>> _open(
    String content,
    Future<void> abort,
  ) async {
    final stream = _repo.ask(
      sessionId: _sessionId!,
      content: content,
      artifactId: artifactId,
      abort: abort,
    );
    final iterator = StreamIterator(stream);
    final hasFirst = await iterator.moveNext();
    return _rest(iterator, hasFirst);
  }

  static Stream<ChatStreamEvent> _rest(
    StreamIterator<ChatStreamEvent> iterator,
    bool hasFirst,
  ) async* {
    if (!hasFirst) return;
    yield iterator.current;
    while (await iterator.moveNext()) {
      yield iterator.current;
    }
  }

  Future<void> _consume(
    Stream<ChatStreamEvent> events,
    ChatMessage question,
    ChatMessage answer,
    Completer<void> abort,
  ) async {
    try {
      await for (final event in events) {
        switch (event) {
          case ChatMetaEvent():
            question.id = event.userMessageId;
            answer.id = event.assistantMessageId;
          case ChatSourcesEvent():
            answer.sources = event.sources;
          case ChatDeltaEvent():
            answer.content += event.text;
          case ChatReplaceEvent():
            answer
              ..content = event.text
              ..status = event.status;
          case ChatDoneEvent():
            answer.status = event.status;
          case ChatErrorEvent():
            answer.status = ChatAnswerStatus.failed;
        }
        _notify();
      }
      // Server đóng luồng mà không có `done`/`error`.
      if (answer.status == ChatAnswerStatus.streaming) {
        answer.status = ChatAnswerStatus.failed;
      }
    } on http.RequestAbortedException {
      answer.status = ChatAnswerStatus.cancelled;
    } on Object {
      // Mất mạng giữa chừng.
      answer.status = abort.isCompleted
          ? ChatAnswerStatus.cancelled
          : ChatAnswerStatus.failed;
    } finally {
      if (identical(_abort, abort)) _abort = null;
      _notify();
    }
  }

  /// Dừng câu đang trả lời. Backend giữ phần đã hiện (CANCELLED).
  void stop() {
    final abort = _abort;
    if (abort == null) return;
    if (!abort.isCompleted) abort.complete();
    // Đánh dấu ngay để nút Dừng đổi lại thành nút Gửi, không chờ luồng đóng.
    for (final m in _messages.reversed) {
      if (m.status == ChatAnswerStatus.streaming) {
        m.status = ChatAnswerStatus.cancelled;
        break;
      }
    }
    _abort = null;
    _notify();
  }

  /// Hỏi lại câu cuối (sau khi câu trả lời bị gián đoạn).
  Future<String?> retry() async {
    final last = _lastQuestion;
    if (last == null) return null;
    return send(last);
  }

  /// 👍 (1) / 👎 (-1). Bấm lại đúng nút đang chọn thì không làm gì — backend
  /// không có route bỏ chấm. Lỗi thì trả lại như cũ và trả câu báo lỗi.
  Future<String?> rate(ChatMessage message, int rating) async {
    if (message.id.isEmpty || message.feedback == rating) return null;
    final before = message.feedback;
    message.feedback = rating;
    _notify();
    try {
      await _repo.feedback(message.id, rating);
      return null;
    } on ApiException catch (e) {
      message.feedback = before;
      _notify();
      return e.message;
    }
  }

  /// Câu tiếng Việt/Anh cho các lý do backend từ chối trước khi trả lời. Route
  /// chat báo lý do ở `details[0].code` ([ApiException.detailCode]).
  static String _refusal(ApiException e) => switch (e.detailCode) {
    'CHAT_QUOTA_EXCEEDED' => appStrings.chatQuotaExceeded,
    'CHAT_BUDGET_EXHAUSTED' => appStrings.chatBudgetExhausted,
    'CHAT_UNAVAILABLE' => appStrings.chatUnavailable,
    'CHAT_ANSWER_RUNNING' => appStrings.chatAnswerRunning,
    // 429 không mã = rate limit theo IP.
    _ when e.statusCode == 429 => appStrings.chatQuotaExceeded,
    _ when e.statusCode == 503 => appStrings.chatUnavailable,
    _ => e.message,
  };

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    stop();
    _deletedSub.cancel();
    _disposed = true;
    super.dispose();
  }
}
