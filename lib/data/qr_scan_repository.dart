import 'dart:async';

import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import '../services/api_client.dart';
import '../state/tour_progress_state.dart';

/// Kết quả `POST /scans/qr` thành công (201 lần quét đầu trong ngày, 200 lần
/// lặp lại): backend đã cho phép trải nghiệm hiện vật này.
class QrScanResult {
  const QrScanResult({
    required this.artifactId,
    required this.artifact,
    required this.created,
  });

  final String artifactId;

  /// Bản hiện vật backend trả (cùng shape `GET /artifacts/:id`).
  final Map<String, dynamic> artifact;
  final bool created;
}

/// Nhánh QR của lượt quét (smartheritage-BE `ScansController.recordQr`):
/// - chỉ tài khoản đăng nhập (401 nếu không có/hết hạn token);
/// - hiện vật phải PUBLISHED (404 nếu không);
/// - địa điểm có gói vé ACTIVE mà tài khoản chưa có SitePass ACTIVE → 403
///   `An ACTIVE SitePass is required for this experience`.
///
/// Lỗi giữ nguyên là [ApiException] để bên gọi phân biệt theo `statusCode`.
class QrScanRepository {
  QrScanRepository({ApiClient? api}) : _api = api ?? ApiClient.instance;

  static QrScanRepository? _instance;

  static QrScanRepository get instance => _instance ??= QrScanRepository();

  @visibleForTesting
  static set instance(QrScanRepository repository) => _instance = repository;

  final ApiClient _api;

  Future<QrScanResult> record(String artifactId, {String? language}) async {
    final data = await _api.post(
      // ApiClient.post không nhận query riêng — ghép thẳng `?language=`.
      language == null
          ? '/scans/qr'
          : '/scans/qr?language=${Uri.encodeQueryComponent(language)}',
      body: {'artifactId': artifactId},
    );
    if (data is! Map<String, dynamic> ||
        data['artifact'] is! Map<String, dynamic>) {
      throw ApiException(appStrings.invalidServerData);
    }
    final artifact = data['artifact'] as Map<String, dynamic>;
    if (artifact['id'] is! String) {
      throw ApiException(appStrings.invalidServerData);
    }
    final resolvedId =
        (data['artifactId'] as String?) ?? artifact['id'] as String;
    final result = QrScanResult(
      artifactId: resolvedId,
      artifact: artifact,
      created: data['created'] == true,
    );
    unawaited(TourProgressController.instance.markSeenToday(resolvedId));
    TourProgressController.instance.onScanSucceeded(artifactId: resolvedId);
    return result;
  }
}
