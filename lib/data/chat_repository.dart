import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import '../services/api_client.dart';

/// Một nguồn trích dẫn của câu trả lời. Số [id] là số `[n]` trong chữ.
///
/// [deepLink] dạng `artifact/<id>`, `blog/<id>`, `attraction/<id>`,
/// `tourism-area/<id>`; FAQ và tài liệu admin tải lên không có trang trong app
/// nên là `null`.
class ChatSource {
  const ChatSource({
    required this.id,
    required this.title,
    this.sourceType = '',
    this.sourceId,
    this.snippet = '',
    this.deepLink,
  });

  factory ChatSource.fromJson(Map<String, dynamic> json) => ChatSource(
    id: (json['id'] as num?)?.toInt() ?? 0,
    title: (json['title'] as String? ?? '').trim(),
    sourceType: json['sourceType'] as String? ?? '',
    sourceId: json['sourceId'] as String?,
    snippet: (json['snippet'] as String? ?? '').trim(),
    deepLink: json['deepLink'] as String?,
  );

  final int id;
  final String title;
  final String sourceType;
  final String? sourceId;
  final String snippet;
  final String? deepLink;

  /// Phần đầu của [deepLink] (`artifact`, `blog`…) và id phía sau.
  (String kind, String id)? get link {
    final raw = deepLink;
    if (raw == null) return null;
    final slash = raw.indexOf('/');
    if (slash <= 0 || slash == raw.length - 1) return null;
    return (raw.substring(0, slash), raw.substring(slash + 1));
  }
}

enum ChatRole { user, assistant }

/// Trạng thái câu trả lời, theo cột `status` của backend.
enum ChatAnswerStatus {
  streaming,
  completed,

  /// Kho tri thức không có thông tin — bot nói "chưa có thông tin".
  noAnswer,

  /// Câu hỏi ngoài phạm vi, model từ chối.
  refused,

  /// Câu trả lời bị chấm là không bám nguồn, đã thay bằng câu an toàn.
  degraded,
  failed,

  /// Khách bấm Dừng (hoặc mất kết nối) giữa chừng; phần đã hiện được giữ.
  cancelled;

  static ChatAnswerStatus parse(String? raw) => switch (raw) {
    'STREAMING' => streaming,
    'NO_ANSWER' => noAnswer,
    'REFUSED' => refused,
    'DEGRADED' => degraded,
    'FAILED' => failed,
    'CANCELLED' => cancelled,
    _ => completed,
  };
}

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    this.status = ChatAnswerStatus.completed,
    this.sources = const [],
    this.feedback,
    this.createdAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final rawSources = json['sources'];
    return ChatMessage(
      id: json['id'] as String? ?? '',
      role: json['role'] == 'USER' ? ChatRole.user : ChatRole.assistant,
      content: json['content'] as String? ?? '',
      status: ChatAnswerStatus.parse(json['status'] as String?),
      sources: [
        if (rawSources is List)
          for (final s in rawSources.whereType<Map<String, dynamic>>())
            ChatSource.fromJson(s),
      ],
      feedback: (json['feedback'] as num?)?.toInt(),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    );
  }

  /// Câu hỏi vừa gửi chưa có id thật tới khi nhận `meta` — tạm để rỗng.
  String id;
  final ChatRole role;
  String content;
  ChatAnswerStatus status;
  List<ChatSource> sources;

  /// 1 = 👍, -1 = 👎, null = chưa chấm.
  int? feedback;
  final DateTime? createdAt;

  bool get isUser => role == ChatRole.user;

  /// Nguồn có số [n], hoặc `null` nếu chữ trỏ tới số không có.
  ChatSource? sourceNumber(int n) {
    for (final s in sources) {
      if (s.id == n) return s;
    }
    return null;
  }
}

/// Một cuộc trò chuyện cũ trong danh sách lịch sử.
class ChatSessionSummary {
  const ChatSessionSummary({
    required this.id,
    this.title,
    this.messageCount = 0,
    this.lastMessageAt,
  });

  factory ChatSessionSummary.fromJson(Map<String, dynamic> json) =>
      ChatSessionSummary(
        id: json['id'] as String? ?? '',
        title: (json['title'] as String?)?.trim(),
        messageCount: (json['messageCount'] as num?)?.toInt() ?? 0,
        lastMessageAt: DateTime.tryParse(
          json['lastMessageAt'] as String? ??
              json['createdAt'] as String? ??
              '',
        ),
      );

  final String id;

  /// Câu hỏi đầu tiên (backend cắt ngắn, đã che SĐT/email). `null` khi phiên
  /// chưa hỏi gì.
  final String? title;
  final int messageCount;
  final DateTime? lastMessageAt;
}

/// Tên trợ lý + câu chào do admin cấu hình (`GET /chat/config`).
class ChatConfig {
  const ChatConfig({
    required this.assistantName,
    required this.greeting,
    required this.enabled,
  });

  factory ChatConfig.fromJson(Map<String, dynamic> json) => ChatConfig(
    assistantName: (json['assistantName'] as String? ?? '').trim(),
    greeting: (json['greeting'] as String? ?? '').trim(),
    enabled: json['enabled'] as bool? ?? false,
  );

  final String assistantName;
  final String greeting;

  /// `false` khi backend tắt chatbot (`RAG_ENABLED=false` hoặc thiếu khoá LLM)
  /// — mọi câu hỏi sẽ bị 503.
  final bool enabled;
}

/// Một sự kiện trong luồng trả lời. Thứ tự theo hợp đồng backend: `meta` →
/// `sources` → (`delta` | `citation`)* → `replace`? → `done` | `error`.
sealed class ChatStreamEvent {
  const ChatStreamEvent();
}

class ChatMetaEvent extends ChatStreamEvent {
  const ChatMetaEvent({
    required this.userMessageId,
    required this.assistantMessageId,
  });
  final String userMessageId;
  final String assistantMessageId;
}

class ChatSourcesEvent extends ChatStreamEvent {
  const ChatSourcesEvent(this.sources);
  final List<ChatSource> sources;
}

class ChatDeltaEvent extends ChatStreamEvent {
  const ChatDeltaEvent(this.text);
  final String text;
}

/// Thay **toàn bộ** chữ đã hiện (model từ chối, hoặc không bám nguồn).
class ChatReplaceEvent extends ChatStreamEvent {
  const ChatReplaceEvent(this.text, this.status);
  final String text;
  final ChatAnswerStatus status;
}

class ChatDoneEvent extends ChatStreamEvent {
  const ChatDoneEvent(this.status);
  final ChatAnswerStatus status;
}

class ChatErrorEvent extends ChatStreamEvent {
  const ChatErrorEvent({required this.code, required this.retryable});
  final String code;
  final bool retryable;
}

/// Chatbot hỏi đáp về di tích (backend RAG, `/chat/*`). Mọi route đều cần
/// đăng nhập.
class ChatRepository {
  ChatRepository({ApiClient? api}) : _api = api ?? ApiClient.instance;

  static ChatRepository _instance = ChatRepository();

  static ChatRepository get instance => _instance;

  @visibleForTesting
  static set instance(ChatRepository repository) => _instance = repository;

  final ApiClient _api;

  Future<ChatConfig> config(String language) async {
    final data = await _api.get('/chat/config', query: {'lang': language});
    if (data is! Map<String, dynamic>) {
      throw ApiException(appStrings.invalidServerData);
    }
    return ChatConfig.fromJson(data);
  }

  /// Mở phiên mới. [artifactId] cho trợ lý biết khách đang xem hiện vật nào
  /// (backend chỉ nhận hiện vật đã xuất bản). Ngôn ngữ chưa có trong Language
  /// Registry hay hiện vật không hợp lệ (400/404) thì mở phiên trơn — một
  /// thông tin phụ không đáng làm khách không hỏi được.
  Future<String> createSession({String? language, String? artifactId}) async {
    final body = <String, dynamic>{
      'languageCode': ?language,
      if (artifactId != null && _uuid.hasMatch(artifactId))
        'context': {'artifactId': artifactId},
    };
    dynamic data;
    try {
      data = await _api.post('/chat/sessions', body: body);
    } on ApiException catch (e) {
      if (body.isEmpty || (e.statusCode != 400 && e.statusCode != 404)) {
        rethrow;
      }
      data = await _api.post('/chat/sessions', body: const <String, dynamic>{});
    }
    final id = data is Map<String, dynamic> ? data['id'] as String? : null;
    if (id == null) throw ApiException(appStrings.invalidServerData);
    return id;
  }

  Future<List<ChatSessionSummary>> sessions() async {
    final data = await _api.get('/chat/sessions', query: {'limit': '50'});
    final raw = data is Map<String, dynamic> ? data['items'] : null;
    return [
      if (raw is List)
        for (final j in raw.whereType<Map<String, dynamic>>())
          ChatSessionSummary.fromJson(j),
    ];
  }

  /// Tin nhắn của phiên, cũ trước mới sau (50 tin gần nhất).
  Future<List<ChatMessage>> messages(String sessionId) async {
    final data = await _api.get(
      '/chat/sessions/${Uri.encodeComponent(sessionId)}/messages',
    );
    final raw = data is Map<String, dynamic> ? data['items'] : null;
    return [
      if (raw is List)
        for (final j in raw.whereType<Map<String, dynamic>>())
          ChatMessage.fromJson(j),
    ];
  }

  final _deletedSessions = StreamController<String>.broadcast();

  /// Id phiên vừa xoá ở màn Lịch sử — màn chat nào đang mở đúng phiên đó tự
  /// về cuộc trò chuyện mới, khỏi hiện tiếp cuộc đã xoá.
  Stream<String> get deletedSessions => _deletedSessions.stream;

  Future<void> deleteSession(String sessionId) async {
    await _api.delete('/chat/sessions/${Uri.encodeComponent(sessionId)}');
    _deletedSessions.add(sessionId);
  }

  Future<void> feedback(String messageId, int rating) => _api.post(
    '/chat/feedback',
    body: {'messageId': messageId, 'rating': rating},
  );

  /// Hỏi và nhận câu trả lời từng đoạn. Bị từ chối trước khi stream (hết lượt,
  /// đang có câu trả lời khác chạy, chatbot tắt…) thì [ApiException] có `code`.
  /// [abort] hoàn thành thì cắt kết nối; backend lưu phần đã trả lời với trạng
  /// thái CANCELLED.
  Stream<ChatStreamEvent> ask({
    required String sessionId,
    required String content,
    String? artifactId,
    Future<void>? abort,
  }) async* {
    final bytes = await _api.postEventStream(
      '/chat/messages',
      body: {
        'sessionId': sessionId,
        'content': content,
        if (artifactId != null && _uuid.hasMatch(artifactId))
          'context': {'artifactId': artifactId},
      },
      abort: abort,
    );
    final lines = bytes
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    await for (final event in parseServerSentEvents(lines)) {
      final parsed = _toEvent(event.$1, event.$2);
      if (parsed != null) yield parsed;
    }
  }

  static ChatStreamEvent? _toEvent(String name, String data) {
    Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(data);
      if (decoded is! Map<String, dynamic>) return null;
      json = decoded;
    } on FormatException {
      return null;
    }
    return switch (name) {
      'meta' => ChatMetaEvent(
        userMessageId: json['userMessageId'] as String? ?? '',
        assistantMessageId: json['assistantMessageId'] as String? ?? '',
      ),
      'sources' => ChatSourcesEvent([
        if (json['sources'] case final List list)
          for (final s in list.whereType<Map<String, dynamic>>())
            ChatSource.fromJson(s),
      ]),
      'delta' => ChatDeltaEvent(json['text'] as String? ?? ''),
      'replace' => ChatReplaceEvent(
        json['text'] as String? ?? '',
        ChatAnswerStatus.parse(json['status'] as String?),
      ),
      'done' => ChatDoneEvent(
        ChatAnswerStatus.parse(json['status'] as String?),
      ),
      'error' => ChatErrorEvent(
        code: json['code'] as String? ?? '',
        retryable: json['retryable'] as bool? ?? false,
      ),
      // `citation` chỉ báo số nguồn vừa được trích — số `[n]` đã nằm sẵn
      // trong chữ nên app không cần.
      _ => null,
    };
  }

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );
}

/// Gom các dòng của luồng SSE thành cặp (tên sự kiện, data). Dòng chú thích
/// (`: ping`) và `retry:` bị bỏ qua; sự kiện kết thúc ở dòng trống.
@visibleForTesting
Stream<(String, String)> parseServerSentEvents(Stream<String> lines) async* {
  var name = 'message';
  final data = <String>[];
  await for (final line in lines) {
    if (line.isEmpty) {
      if (data.isNotEmpty) yield (name, data.join('\n'));
      name = 'message';
      data.clear();
      continue;
    }
    if (line.startsWith(':')) continue;
    final colon = line.indexOf(':');
    final field = colon < 0 ? line : line.substring(0, colon);
    var value = colon < 0 ? '' : line.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    if (field == 'event') {
      name = value;
    } else if (field == 'data') {
      data.add(value);
    }
  }
  // Server đóng luồng mà không có dòng trống cuối.
  if (data.isNotEmpty) yield (name, data.join('\n'));
}
