import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../l10n/l10n.dart';
import 'token_store.dart';

/// Lỗi trả về từ backend hoặc lỗi mạng, đã gói thành thông điệp tiếng Việt
/// đủ để hiển thị thẳng cho người dùng.
class ApiException implements Exception {
  ApiException(
    this.message, {
    this.statusCode,
    this.isNetwork = false,
    this.code,
    this.details,
    this.detailCode,
    this.visitorTransferChallengeId,
  });

  final String message;
  final int? statusCode;

  /// Mã lỗi máy đọc của backend (vd. `PAY2S_DISABLED`, `TICKET_ALREADY_EXISTS`),
  /// nếu body có trường `code` dạng chuỗi.
  final String? code;

  /// Trường `details` dạng object (vd. hợp đồng VE-API v1 mục 2) hoặc phần tử
  /// đầu của `details` dạng mảng.
  final Map<String, dynamic>? details;

  /// Mã lỗi máy đọc trong `details[0].code` (vd. `SITE_PASS_REQUIRED`,
  /// `INDOOR_NO_ROUTE` của chỉ đường trong nhà), nếu body có. Tách khỏi
  /// [code] để không đổi nghĩa của [code] ở các route đã dùng nó.
  final String? detailCode;

  /// Thử thách chuyển phiên của lần đăng nhập vừa được máy chủ xác thực.
  final String? visitorTransferChallengeId;

  /// `true` khi không gọi tới được server (mất mạng, server chưa bật, timeout).
  /// Bên gọi dùng cờ này để quyết định có rơi về dữ liệu mock hay không.
  final bool isNetwork;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// HTTP client cho smartheritage-BE: gắn bearer token, tự làm mới khi 401,
/// và quy mọi lỗi về [ApiException].
class ApiClient {
  ApiClient({http.Client? httpClient, String? baseUrl})
      : _http = httpClient ?? http.Client(),
        _baseUrl = baseUrl ?? '';

  static final ApiClient instance = ApiClient();

  final http.Client _http;
  final String _baseUrl;

  String get baseUrl => _baseUrl.isEmpty ? AppConfig.apiBaseUrl : _baseUrl;

  /// Gọi khi refresh token cũng hỏng — phiên coi như chết, bên trên phải
  /// đưa người dùng về trạng thái khách.
  void Function()? onSessionExpired;

  /// Chặn hai request 401 cùng lúc kích hoạt hai lần refresh: request thứ hai
  /// chờ đúng cái refresh đang chạy.
  Future<bool>? _refreshing;

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);

  /// [headers] cho vài route cần header riêng, vd. `Idempotency-Key` khi tạo
  /// đơn thanh toán.
  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, String>? headers,
  }) => _send('POST', path, body: body, headers: headers);

  Future<dynamic> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  Future<dynamic> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);

  Future<dynamic> delete(String path, {Object? body}) =>
      _send('DELETE', path, body: body);

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    Map<String, String>? headers,
    bool allowRefresh = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(
      queryParameters: query?.isEmpty ?? true ? null : query,
    );

    final request = http.Request(method, uri)
      ..headers['accept'] = 'application/json';
    if (headers != null) request.headers.addAll(headers);
    final token = TokenStore.instance.accessToken;
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    http.Response response;
    try {
      final streamed = await _http
          .send(request)
          .timeout(AppConfig.requestTimeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException(appStrings.serverTimeout, isNetwork: true);
    } on SocketException {
      throw ApiException(appStrings.serverUnreachable, isNetwork: true);
    } on http.ClientException {
      throw ApiException(appStrings.serverUnreachable, isNetwork: true);
    }

    // 401 kèm refresh token còn sống → làm mới rồi gửi lại đúng một lần.
    // allowRefresh=false ở lần thứ hai để 401 tiếp theo không thành vòng lặp.
    if (response.statusCode == 401 &&
        allowRefresh &&
        TokenStore.instance.hasSession) {
      if (await _refreshSession()) {
        return _send(method, path, query: query, body: body,
            headers: headers, allowRefresh: false);
      }
    }

    return _decode(response);
  }

  /// POST trả Server-Sent Events (`/chat/messages`): trả luồng byte của body
  /// khi server đã nhận câu hỏi. Bị từ chối trước khi stream thì backend trả
  /// JSON thường → [ApiException] như mọi route khác.
  ///
  /// Chỉ chờ [AppConfig.requestTimeout] tới lúc có header; phần thân không
  /// giới hạn thời gian vì câu trả lời có thể chạy lâu (server ping mỗi 15 s).
  /// [abort] hoàn thành thì cắt kết nối (nút Dừng) — luồng ném
  /// [http.RequestAbortedException], bên gọi tự bắt.
  Future<Stream<List<int>>> postEventStream(
    String path, {
    required Object body,
    Future<void>? abort,
    bool allowRefresh = true,
  }) async {
    final request = http.AbortableRequest(
      'POST',
      Uri.parse('$baseUrl$path'),
      abortTrigger: abort,
    )
      ..headers['accept'] = 'text/event-stream'
      ..headers['content-type'] = 'application/json'
      ..body = jsonEncode(body);
    final token = TokenStore.instance.accessToken;
    if (token != null) request.headers['authorization'] = 'Bearer $token';

    http.StreamedResponse streamed;
    try {
      streamed = await _http.send(request).timeout(AppConfig.requestTimeout);
    } on http.RequestAbortedException {
      rethrow;
    } on TimeoutException {
      throw ApiException(appStrings.serverTimeout, isNetwork: true);
    } on SocketException {
      throw ApiException(appStrings.serverUnreachable, isNetwork: true);
    } on http.ClientException {
      throw ApiException(appStrings.serverUnreachable, isNetwork: true);
    }

    final status = streamed.statusCode;
    if (status == 401 && allowRefresh && TokenStore.instance.hasSession) {
      await streamed.stream.drain<void>();
      if (await _refreshSession()) {
        return postEventStream(path,
            body: body, abort: abort, allowRefresh: false);
      }
      throw ApiException(_genericError(status), statusCode: status);
    }
    if (status >= 300) {
      _decode(await http.Response.fromStream(streamed));
      throw ApiException(_genericError(status), statusCode: status);
    }
    return streamed.stream;
  }

  dynamic _decode(http.Response response) {
    final body = response.body;
    final status = response.statusCode;

    String fallback() {
      if (status == 429) {
        final value = response.headers.entries
            .where((entry) => entry.key.toLowerCase() == 'retry-after')
            .firstOrNull
            ?.value;
        final seconds = int.tryParse(value?.trim() ?? '');
        if (seconds != null && seconds > 0) {
          return appStrings.error429Wait(seconds);
        }
      }
      return _genericError(status);
    }

    if (status == 204 || body.isEmpty) {
      if (status >= 400) throw ApiException(fallback(), statusCode: status);
      return null;
    }

    dynamic parsed;
    try {
      parsed = jsonDecode(body);
    } on FormatException {
      // Sai baseUrl hay đụng proxy thì server trả HTML — đừng ném lỗi parse
      // khó hiểu ra màn hình.
      throw ApiException(fallback(), statusCode: status);
    }

    if (status >= 400) {
      final message = status != 429 && parsed is Map && parsed['message'] is String
          ? parsed['message'] as String
          : fallback();
      final code = parsed is Map && parsed['code'] is String
          ? parsed['code'] as String
          : null;
      final rawDetails = parsed is Map ? parsed['details'] : null;
      final detailsMap = rawDetails is Map
          ? Map<String, dynamic>.from(rawDetails)
          : null;
      final detail = _firstDetail(parsed);
      final detailCode = detail?['code'];
      final challengeId = detail?['challengeId'];
      throw ApiException(
        message,
        statusCode: status,
        code: code,
        details: detailsMap ?? detail,
        detailCode: detailCode is String && detailCode.isNotEmpty ? detailCode : null,
        visitorTransferChallengeId: status == 409 &&
                detailCode == 'VISITOR_SESSION_ACTIVE' &&
                challengeId is String &&
                challengeId.isNotEmpty
            ? challengeId
            : null,
      );
    }
    return parsed;
  }

  static Map<String, dynamic>? _firstDetail(Object? parsed) {
    if (parsed is! Map) return null;
    final details = parsed['details'];
    if (details is! List || details.isEmpty) return null;
    final first = details.first;
    return first is Map<String, dynamic> ? first : null;
  }

  String _genericError(int status) => switch (status) {
        400 => appStrings.error400,
        401 => appStrings.error401,
        403 => appStrings.error403,
        404 => appStrings.error404,
        429 => appStrings.error429,
        _ => appStrings.errorServer(status),
      };

  Future<bool> _refreshSession() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  // ---- Media được bảo vệ (RELEASE-BE-02) -----------------------------------

  /// Audio/video trong `/uploads/audio|video/` của CHÍNH backend API cần
  /// `Authorization: Bearer` (kể cả khi tua — mỗi request Range). Host khác
  /// không bao giờ nhận token.
  bool isProtectedMediaUrl(String url) {
    final u = Uri.tryParse(url);
    final api = Uri.tryParse(baseUrl);
    if (u == null || api == null || !u.hasScheme) return false;
    return u.scheme == api.scheme &&
        u.host == api.host &&
        u.port == api.port &&
        (u.path.startsWith('/uploads/audio/') ||
            u.path.startsWith('/uploads/video/'));
  }

  /// Header cho player: chỉ media được bảo vệ mới có Bearer; access token sắp
  /// hết hạn (≤ 60 s) thì làm mới trước, để player không nhận 401 giữa chừng.
  /// Rỗng khi không có phiên — player sẽ nhận 401 và [probeMedia] giải thích.
  Future<Map<String, String>> mediaHeaders(String url) async {
    if (!isProtectedMediaUrl(url) || !TokenStore.instance.hasSession) {
      return const {};
    }
    if (accessTokenExpiresSoon) await _refreshSession();
    final token = TokenStore.instance.accessToken;
    return token == null ? const {} : {'authorization': 'Bearer $token'};
  }

  /// Đang có phiên và access token hết hạn trong 60 s tới (hoặc không đọc
  /// được hạn). Khách chưa đăng nhập: luôn `false` — không có gì để làm mới.
  bool get accessTokenExpiresSoon {
    if (!TokenStore.instance.hasSession) return false;
    final exp = _jwtExpiry(TokenStore.instance.accessToken);
    return exp == null ||
        exp.isBefore(DateTime.now().add(const Duration(seconds: 60)));
  }

  static DateTime? _jwtExpiry(String? jwt) {
    final parts = jwt?.split('.');
    if (parts == null || parts.length != 3) return null;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final exp = payload is Map ? payload['exp'] : null;
      return exp is int
          ? DateTime.fromMillisecondsSinceEpoch(exp * 1000)
          : null;
    } catch (_) {
      return null;
    }
  }

  /// Player chỉ báo "không mở được" — hỏi lại backend bằng 1 byte (Range) qua
  /// phiên hiện có (401 thì refresh một lần) để biết vì sao. Trả mã HTTP;
  /// `null` khi mất mạng.
  Future<int?> probeMedia(String url) async {
    if (!isProtectedMediaUrl(url) || !TokenStore.instance.hasSession) {
      return null;
    }
    Future<int> once() async {
      final headers = await mediaHeaders(url);
      final response = await _http
          .get(Uri.parse(url), headers: {...headers, 'range': 'bytes=0-0'})
          .timeout(AppConfig.requestTimeout);
      return response.statusCode;
    }

    try {
      var status = await once();
      if (status == 401 &&
          TokenStore.instance.hasSession &&
          await _refreshSession()) {
        status = await once();
      }
      return status;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _doRefresh() async {
    final store = TokenStore.instance;
    final refreshToken = store.refreshToken;
    if (refreshToken == null) return false;
    try {
      // Không đi qua _send: request này phải là ẩn danh và không được phép
      // tự gọi refresh lần nữa.
      final response = await _http
          .post(
            Uri.parse('$baseUrl/auth/refresh'),
            headers: const {
              'content-type': 'application/json',
              'accept': 'application/json',
            },
            body: jsonEncode({'refreshToken': refreshToken}),
          )
          .timeout(AppConfig.requestTimeout);
      // Một lần đăng nhập mới có thể hoàn tất trong lúc chờ refresh cũ.
      if (store.refreshToken != refreshToken) return false;
      // Chỉ 400/401/403 nghĩa là refresh token bị từ chối → phiên hết thật.
      // 429/5xx là lỗi tạm của server: giữ phiên, lần sau thử lại (QA TC_MOB_05).
      if (isSessionRejectedStatus(response.statusCode)) {
        await store.clear();
        if (!store.hasSession) onSessionExpired?.call();
        return false;
      }
      if (response.statusCode >= 400) return false;
      // Body sai dạng (thiếu token, sai kiểu) không được làm văng TypeError
      // (QA TC_MOB_06): coi như lỗi tạm, giữ token cũ.
      final decoded = jsonDecode(response.body);
      final data = decoded is Map<String, dynamic> ? decoded : null;
      final nextAccessToken = data?['accessToken'];
      final nextRefreshToken = data?['refreshToken'];
      if (nextAccessToken is! String ||
          nextAccessToken.isEmpty ||
          nextRefreshToken is! String ||
          nextRefreshToken.isEmpty) {
        return false;
      }
      await store.save(
        accessToken: nextAccessToken,
        refreshToken: nextRefreshToken,
      );
      return store.refreshToken == nextRefreshToken;
    } catch (_) {
      // Lỗi mạng thì giữ nguyên token — lần sau còn thử lại được.
      return false;
    }
  }
}

/// Mã trả về của `/auth/refresh` cho biết refresh token bị từ chối hẳn.
/// Mọi mã khác (429, 5xx…) là lỗi tạm — không được xoá phiên.
bool isSessionRejectedStatus(int status) =>
    status == 400 || status == 401 || status == 403;

/// Ép kiểu JSON an toàn (QA TC_MOB_06): sai kiểu thì ném [ApiException] — thứ
/// mà mọi màn hình đã bắt — thay vì `TypeError` làm treo spinner/crash Future.
Map<String, dynamic> asJsonMap(Object? data) {
  if (data is Map<String, dynamic>) return data;
  throw ApiException(appStrings.invalidServerData);
}

/// Trường bắt buộc kiểu [T] của một object JSON; thiếu/sai kiểu → [ApiException].
T requireJsonField<T>(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is T) return value;
  throw ApiException(appStrings.invalidServerData);
}
