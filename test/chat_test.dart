import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:smartheritage/data/chat_repository.dart';
import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/data/review_repository.dart';
import 'package:smartheritage/screens/artifact/artifact_detail_screen.dart';
import 'package:smartheritage/screens/chat/chat_screen.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/theme/app_theme.dart';

const _base = 'http://test.local/api/v1';
const _session = '11111111-2222-4333-8444-555555555555';
const _oldSession = '99999999-2222-4333-8444-555555555555';
const _answerId = 'aaaaaaaa-2222-4333-8444-555555555555';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

String _sse(List<(String, Object)> events) {
  final b = StringBuffer('retry: 3000\n\n: ping\n\n');
  for (final (name, data) in events) {
    b.write('event: $name\ndata: ${jsonEncode(data)}\n\n');
  }
  return b.toString();
}

const _source = {
  'id': 1,
  'sourceType': 'ARTIFACT',
  'sourceId': 'bell',
  'title': 'Chuông đồng — Lịch sử',
  'snippet': 'Chuông được đúc năm 1868 dưới triều Tự Đức.',
  'deepLink': 'artifact/bell',
};

List<(String, Object)> _goodAnswer() => [
  (
    'meta',
    {
      'sessionId': _session,
      'userMessageId': 'q1',
      'assistantMessageId': _answerId,
      'language': 'vi',
    },
  ),
  (
    'sources',
    {
      'sources': [_source],
    },
  ),
  ('delta', {'text': 'Chuông được đúc năm **1868** '}),
  ('delta', {'text': '[1].'}),
  ('citation', {'sourceId': 1}),
  (
    'done',
    {
      'status': 'COMPLETED',
      'fromCache': false,
      'citedSourceIds': [1],
    },
  ),
];

/// Backend chat giả.
class _Backend {
  final requests = <http.Request>[];
  bool enabled = true;
  http.Response? askResponse;
  List<(String, Object)> answer = _goodAnswer();

  ApiClient api() => ApiClient(
    baseUrl: _base,
    httpClient: MockClient((req) async {
      requests.add(req);
      final path = req.url.path.replaceFirst('/api/v1', '');
      if (path == '/chat/config') {
        return _json({
          'assistantName': 'Hướng dẫn viên Huế',
          'greeting': 'Chào bạn, hỏi tôi về bảo tàng nhé!',
          'language': 'vi',
          'enabled': enabled,
        });
      }
      if (path == '/chat/sessions' && req.method == 'POST') {
        return _json({'id': _session, 'languageCode': 'vi'}, 201);
      }
      if (path == '/chat/sessions' && req.method == 'GET') {
        return _json({
          'items': [
            {
              'id': _oldSession,
              'title': 'Giờ mở cửa?',
              'messageCount': 2,
              'lastMessageAt': '2026-11-30T03:00:00.000Z',
            },
            {'id': 'empty', 'title': null, 'messageCount': 0},
          ],
          'total': 2,
        });
      }
      if (path == '/chat/sessions/$_oldSession/messages') {
        return _json({
          'items': [
            {
              'id': 'u0',
              'role': 'USER',
              'content': 'Giờ mở cửa?',
              'status': 'COMPLETED',
            },
            {
              'id': 'a0',
              'role': 'ASSISTANT',
              'content': 'Mở cửa 8h–17h hằng ngày.',
              'status': 'COMPLETED',
              'sources': [],
              'feedback': 1,
            },
          ],
        });
      }
      if (path == '/chat/messages') {
        return askResponse ??
            http.Response.bytes(
              utf8.encode(_sse(answer)),
              200,
              headers: const {'content-type': 'text/event-stream'},
            );
      }
      if (path == '/chat/feedback') return http.Response('', 204);
      if (path == '/chat/sessions/$_oldSession' && req.method == 'DELETE') {
        return http.Response('', 204);
      }
      return _json(const {}, 404);
    }),
  );
}

void main() {
  late _Backend backend;
  late ChatRepository originalRepo;

  setUp(() {
    backend = _Backend();
    originalRepo = ChatRepository.instance;
    ChatRepository.instance = ChatRepository(api: backend.api());
    AuthController.instance.setTestSession();
  });

  tearDown(() {
    ChatRepository.instance = originalRepo;
    AuthController.instance.resetForTest();
  });

  Future<void> openChatScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const ChatScreen()),
    );
    await tester.pumpAndSettle();
  }

  /// Nút Gửi chỉ bật sau khi ô nhập có chữ — cần một khung hình.
  Future<void> ask(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byTooltip('Gửi'));
    await tester.pumpAndSettle();
  }

  test('đọc SSE: bỏ ping/retry, gom nhiều dòng data', () async {
    final events = await parseServerSentEvents(
      Stream.fromIterable([
        'retry: 3000',
        '',
        ': ping',
        'event: delta',
        'data: {"text":"a"}',
        '',
        'data: x',
        'data: y',
        '',
        'event: done',
        'data: {}',
      ]),
    ).toList();
    expect(events, [
      ('delta', '{"text":"a"}'),
      ('message', 'x\ny'),
      ('done', '{}'),
    ]);
  });

  test('mã lỗi chat nằm ở details[0].code', () async {
    final api = ApiClient(
      baseUrl: _base,
      httpClient: MockClient(
        (_) async => _json({
          'status': 429,
          'message': 'quota',
          'details': [
            {'code': 'CHAT_QUOTA_EXCEEDED'},
          ],
        }, 429),
      ),
    );
    await expectLater(
      api.get('/x'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.detailCode,
          'detailCode',
          'CHAT_QUOTA_EXCEEDED',
        ),
      ),
    );
  });

  test('số trích dẫn trong chữ, cả dạng [1, 2], không lặp', () {
    expect(citedSourceNumbers('a [2] b [1, 2] c [3]'), [2, 1, 3]);
  });

  test('câu trả lời không hiện số trích dẫn, dấu câu dính lại chữ', () {
    final spans = answerSpans(
      ChatMessage(
        id: 'a1',
        role: ChatRole.assistant,
        content:
            'Trưng bày **Trống Đồng** đó bạn [1] [2]. Hỏi thêm [1, 2]?\n- Ý [3]',
      ),
    );
    expect(spans.whereType<WidgetSpan>(), isEmpty);
    expect(
      TextSpan(children: spans).toPlainText(),
      'Trưng bày Trống Đồng đó bạn. Hỏi thêm?\n• Ý',
    );
  });

  testWidgets('hỏi: mở phiên, chữ chảy về, số nguồn bấm được, 👍', (
    tester,
  ) async {
    await openChatScreen(tester);
    expect(find.text('Hướng dẫn viên Huế'), findsOneWidget);
    expect(find.text('Chào bạn, hỏi tôi về bảo tàng nhé!'), findsOneWidget);

    await tester.tap(find.text('Có hiện vật nào nổi bật?'));
    await tester.pumpAndSettle();

    final sent = backend.requests.singleWhere(
      (r) => r.url.path.endsWith('/chat/messages'),
    );
    expect(jsonDecode(sent.body), {
      'sessionId': _session,
      'content': 'Có hiện vật nào nổi bật?',
    });
    expect(sent.headers['accept'], 'text/event-stream');
    final create = backend.requests.singleWhere(
      (r) => r.method == 'POST' && r.url.path.endsWith('/chat/sessions'),
    );
    expect(jsonDecode(create.body), {'languageCode': 'vi'});

    // Gợi ý biến mất khi đã hỏi; chữ **đậm** không còn dấu sao, [1] bị bỏ khỏi chữ.
    expect(find.text('Có hiện vật nào nổi bật?'), findsOneWidget);
    expect(find.textContaining('1868', findRichText: true), findsOneWidget);
    expect(find.textContaining('**', findRichText: true), findsNothing);
    expect(find.textContaining('[1]', findRichText: true), findsNothing);

    // Chip nguồn dưới câu trả lời → bảng nguồn.
    await tester.tap(find.text('Chuông đồng — Lịch sử'));
    await tester.pumpAndSettle();
    expect(
      find.text('Chuông được đúc năm 1868 dưới triều Tự Đức.'),
      findsOneWidget,
    );
    expect(find.text('Hiện vật'), findsOneWidget);
    Navigator.of(tester.element(find.text('Hiện vật'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Hữu ích'));
    await tester.pumpAndSettle();
    final rate = backend.requests.singleWhere(
      (r) => r.url.path.endsWith('/chat/feedback'),
    );
    expect(jsonDecode(rate.body), {'messageId': _answerId, 'rating': 1});
    expect(find.byIcon(Icons.thumb_up), findsOneWidget);

    // Câu thứ hai dùng lại phiên, không mở phiên mới.
    await ask(tester, 'Còn gì nữa?');
    expect(
      backend.requests.where((r) => r.url.path.endsWith('/chat/messages')),
      hasLength(2),
    );
    expect(
      backend.requests.where(
        (r) => r.method == 'POST' && r.url.path.endsWith('/chat/sessions'),
      ),
      hasLength(1),
    );
  });

  testWidgets('bị từ chối (429 hết lượt): báo lỗi, trả chữ về ô nhập', (
    tester,
  ) async {
    backend.askResponse = _json({
      'status': 429,
      'message': 'Too many questions',
      'details': [
        {'code': 'CHAT_QUOTA_EXCEEDED'},
      ],
    }, 429);
    await openChatScreen(tester);
    await ask(tester, 'Giờ mở cửa?');

    expect(find.textContaining('hỏi nhiều câu liên tiếp'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Giờ mở cửa?',
    );
    // Bong bóng câu hỏi bị gỡ — chỉ còn chữ trong ô nhập.
    expect(find.text('Giờ mở cửa?'), findsOneWidget);
  });

  testWidgets('lỗi giữa chừng: giữ phần đã hiện, có nút Hỏi lại', (
    tester,
  ) async {
    backend.answer = [
      ('meta', {'userMessageId': 'q1', 'assistantMessageId': _answerId}),
      ('delta', {'text': 'Chuông được'}),
      ('error', {'code': 'ANSWER_FAILED', 'message': 'x', 'retryable': true}),
    ];
    await openChatScreen(tester);
    await ask(tester, 'Chuông?');

    expect(
      find.textContaining('Chuông được', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Câu trả lời bị gián đoạn.'), findsOneWidget);
    expect(find.byTooltip('Hữu ích'), findsNothing);

    backend.answer = _goodAnswer();
    await tester.tap(find.text('Hỏi lại'));
    await tester.pumpAndSettle();
    expect(
      backend.requests.where((r) => r.url.path.endsWith('/chat/messages')),
      hasLength(2),
    );
    expect(find.textContaining('1868', findRichText: true), findsOneWidget);
  });

  testWidgets('chatbot tắt: có dải báo, không gửi được', (tester) async {
    backend.enabled = false;
    await openChatScreen(tester);
    expect(
      find.text('Trợ lý ảo đang tạm nghỉ. Vui lòng quay lại sau.'),
      findsOneWidget,
    );
    expect(find.text('Có hiện vật nào nổi bật?'), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
  });

  testWidgets('lịch sử: bỏ phiên rỗng, chọn phiên cũ thì tải lại tin', (
    tester,
  ) async {
    await openChatScreen(tester);
    await tester.tap(find.byTooltip('Lịch sử trò chuyện'));
    await tester.pumpAndSettle();

    expect(find.text('Giờ mở cửa?'), findsOneWidget);
    expect(find.text('Cuộc trò chuyện'), findsNothing);

    await tester.tap(find.text('Giờ mở cửa?'));
    await tester.pumpAndSettle();
    expect(
      find.text('Mở cửa 8h–17h hằng ngày.', findRichText: true),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.thumb_up), findsOneWidget);

    // Hỏi tiếp trong phiên cũ — không mở phiên mới.
    await ask(tester, 'Thứ hai có mở không?');
    final sent = backend.requests.lastWhere(
      (r) => r.url.path.endsWith('/chat/messages'),
    );
    expect(jsonDecode(sent.body)['sessionId'], _oldSession);
    expect(
      backend.requests.where(
        (r) => r.method == 'POST' && r.url.path.endsWith('/chat/sessions'),
      ),
      isEmpty,
    );
  });

  testWidgets('xoá trong lịch sử đúng cuộc đang mở thì màn chat về cuộc mới', (
    tester,
  ) async {
    await openChatScreen(tester);
    await tester.tap(find.byTooltip('Lịch sử trò chuyện'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Giờ mở cửa?'));
    await tester.pumpAndSettle();
    const oldAnswer = 'Mở cửa 8h–17h hằng ngày.';
    expect(find.text(oldAnswer, findRichText: true), findsOneWidget);

    await tester.tap(find.byTooltip('Lịch sử trò chuyện'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Xoá'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Xoá'));
    await tester.pumpAndSettle();
    expect(find.text('Giờ mở cửa?'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Cuộc đã xoá không còn; gợi ý câu hỏi hiện lại như cuộc mới.
    expect(find.text(oldAnswer, findRichText: true), findsNothing);
    expect(find.text('Có hiện vật nào nổi bật?'), findsOneWidget);

    // Câu kế tiếp mở phiên mới, không gửi vào phiên đã xoá.
    await ask(tester, 'Xin chào');
    expect(
      backend.requests.where(
        (r) => r.method == 'POST' && r.url.path.endsWith('/chat/sessions'),
      ),
      hasLength(1),
    );
    final sent = backend.requests.lastWhere(
      (r) => r.url.path.endsWith('/chat/messages'),
    );
    expect(jsonDecode(sent.body)['sessionId'], _session);
  });

  testWidgets('chạm ra ngoài ô nhập thì ẩn bàn phím, bấm Gửi thì giữ', (
    tester,
  ) async {
    await openChatScreen(tester);
    await tester.showKeyboard(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Xin chào');
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byTooltip('Gửi'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.text('Hướng dẫn viên Huế'));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('trang hiện vật (V2): nút trợ lý mở chat theo hiện vật', (
    tester,
  ) async {
    const artifactId = 'bbbbbbbb-2222-4333-8444-555555555555';
    final reviews = ReviewRepository.instance;
    ReviewRepository.instance = ReviewRepository(
      api: ApiClient(
        baseUrl: _base,
        httpClient: MockClient((_) async => http.Response('[]', 200)),
      ),
    );
    ArtifactDetailScreen.showChat = true;
    addTearDown(() {
      ArtifactDetailScreen.showChat = false;
      ReviewRepository.instance = reviews;
    });

    final artifact = Artifact.fromJson({
      'id': artifactId,
      'name': 'Chuông đồng',
    });
    await tester.pumpWidget(
      MaterialApp(home: ArtifactDetailScreen(artifact: artifact)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hỏi trợ lý ảo'));
    await tester.pumpAndSettle();

    expect(find.text('Đang hỏi về Chuông đồng'), findsOneWidget);
    expect(find.text('Hiện vật này có lịch sử ra sao?'), findsOneWidget);
    await tester.tap(find.text('Hiện vật này có lịch sử ra sao?'));
    await tester.pumpAndSettle();

    final create = backend.requests.singleWhere(
      (r) => r.method == 'POST' && r.url.path.endsWith('/chat/sessions'),
    );
    expect(jsonDecode(create.body)['context'], {'artifactId': artifactId});
    final sent = backend.requests.singleWhere(
      (r) => r.url.path.endsWith('/chat/messages'),
    );
    expect(jsonDecode(sent.body)['context'], {'artifactId': artifactId});
  });

  testWidgets('tab trợ lý: khách thấy lời mời, đổi tài khoản thì xoá cuộc cũ', (
    tester,
  ) async {
    AuthController.instance.resetForTest();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const ChatScreen(embedded: true),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Đăng nhập để hỏi trợ lý ảo'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    // Khách không gọi `/chat/*` (cần đăng nhập).
    expect(backend.requests, isEmpty);

    AuthController.instance.setTestSession();
    await tester.pumpAndSettle();
    expect(find.text('Hướng dẫn viên Huế'), findsOneWidget);
    await ask(tester, 'Có gì hay?');
    expect(find.textContaining('1868', findRichText: true), findsOneWidget);

    AuthController.instance.resetForTest();
    await tester.pumpAndSettle();
    expect(find.text('Đăng nhập để hỏi trợ lý ảo'), findsOneWidget);

    AuthController.instance.setTestSession(id: 'other-user');
    await tester.pumpAndSettle();
    expect(find.textContaining('1868', findRichText: true), findsNothing);
    expect(find.text('Có hiện vật nào nổi bật?'), findsOneWidget);
  });
}
