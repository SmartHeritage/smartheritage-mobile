import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import '../services/api_client.dart';

/// Gói vé đang bán của một địa điểm (`GET /payments/packages`). Mỗi địa điểm
/// có tối đa một gói ACTIVE; không có gói nghĩa là địa điểm miễn phí.
class SitePackage {
  const SitePackage({
    required this.id,
    required this.tourismAreaId,
    required this.name,
    required this.amount,
    this.description,
  });

  factory SitePackage.fromJson(Map<String, dynamic> json) => SitePackage(
    id: (json['id'] as String?) ?? '',
    tourismAreaId: (json['tourismAreaId'] as String?) ?? '',
    name: (json['name'] as String?) ?? '',
    amount: (json['amount'] as num?)?.toInt() ?? 0,
    description: _text(json['description']),
  );

  final String id;
  final String tourismAreaId;
  final String name;

  /// Đồng, số nguyên — backend chỉ bán bằng VND.
  final int amount;
  final String? description;
}

/// Vé đã mua (`GET /payments/passes`). Backend chỉ chặn trải nghiệm khi
/// không có vé ACTIVE còn hạn; `expiresAt` null = không hết hạn.
class SitePass {
  const SitePass({
    required this.id,
    required this.tourismAreaId,
    required this.status,
    this.activatedAt,
    this.expiresAt,
  });

  factory SitePass.fromJson(Map<String, dynamic> json) => SitePass(
    id: (json['id'] as String?) ?? '',
    tourismAreaId: (json['tourismAreaId'] as String?) ?? '',
    status: (json['status'] as String?) ?? '',
    activatedAt: _date(json['activatedAt']),
    expiresAt: _date(json['expiresAt']),
  );

  final String id;
  final String tourismAreaId;
  final String status;
  final DateTime? activatedAt;
  final DateTime? expiresAt;

  /// Cùng điều kiện với `canUseExperience` của backend. Gói mua ngoài giờ mở
  /// cửa chỉ có hiệu lực từ lần mở cửa kế tiếp (`activatedAt` ở tương lai).
  bool isActiveAt(DateTime now) =>
      status == 'ACTIVE' &&
      (activatedAt == null || !activatedAt!.isAfter(now)) &&
      (expiresAt == null || expiresAt!.isAfter(now));
}

enum PaymentOrderStatus { pending, paid, cancelled }

/// Đơn mua vé qua Pay2S (`POST/GET /payments/orders`).
class PaymentOrder {
  const PaymentOrder({
    required this.id,
    required this.tourismAreaId,
    required this.status,
    required this.amount,
    this.packageName = '',
    this.merchantOrderId = '',
    this.payUrl,
    this.initializationFailed = false,
  });

  factory PaymentOrder.fromJson(Map<String, dynamic> json) => PaymentOrder(
    id: (json['id'] as String?) ?? '',
    tourismAreaId: (json['tourismAreaId'] as String?) ?? '',
    status: switch (json['status']) {
      'PAID' => PaymentOrderStatus.paid,
      'CANCELLED' => PaymentOrderStatus.cancelled,
      _ => PaymentOrderStatus.pending,
    },
    amount: (json['amount'] as num?)?.toInt() ?? 0,
    packageName: (json['packageName'] as String?) ?? '',
    merchantOrderId: (json['merchantOrderId'] as String?) ?? '',
    payUrl: _text(json['payUrl']),
    initializationFailed: json['initializationError'] != null,
  );

  final String id;
  final String tourismAreaId;
  final PaymentOrderStatus status;
  final int amount;
  final String packageName;

  /// Mã đơn gửi sang Pay2S (`orderId` bên Pay2S) — dùng nhận ra lúc trang
  /// thanh toán chuyển hướng về sau khi trả.
  final String merchantOrderId;

  /// Link trang thanh toán Pay2S. Null khi Pay2S chưa trả link.
  final String? payUrl;

  /// Pay2S từ chối/không trả lời lúc tạo link. Đơn vẫn PENDING; khách tự huỷ
  /// được (`POST /payments/orders/:id/cancel`) rồi mua lại.
  final bool initializationFailed;

  /// Đơn chờ mà không có link — không thể trả tiền qua app, chỉ huỷ được.
  bool get isStuck => status == PaymentOrderStatus.pending && payUrl == null;
}

/// Lỗi mua vé đã dịch sang câu cho khách. [alreadyOwned] khi backend báo
/// tài khoản đã có vé (409) — màn mua vé tải lại thay vì báo lỗi.
class TicketException implements Exception {
  TicketException(
    this.message, {
    this.alreadyOwned = false,
    this.isNetwork = false,
  });

  final String message;
  final bool alreadyOwned;

  /// Không gọi được server: giữ nguyên Idempotency-Key để bấm lại không
  /// tạo đơn thứ hai (backend trả lại đúng đơn cũ).
  final bool isNetwork;

  @override
  String toString() => message;
}

/// Vé tham quan theo địa điểm: gói đang bán, vé đã mua, đơn Pay2S.
///
/// Backend chặn quét beacon/QR ở địa điểm có gói ACTIVE khi tài khoản chưa
/// có vé (`canUseExperience`); app chỉ mua và hiển thị, không tự chặn thêm.
class TicketRepository {
  TicketRepository({ApiClient? api}) : _api = api ?? ApiClient.instance;

  static TicketRepository? _instance;

  static TicketRepository get instance => _instance ??= TicketRepository();

  @visibleForTesting
  static set instance(TicketRepository repository) => _instance = repository;

  final ApiClient _api;

  /// Gói đang bán của địa điểm, null khi địa điểm không bán vé (miễn phí).
  /// Route public, khách chưa đăng nhập cũng gọi được.
  Future<SitePackage?> packageFor(String tourismAreaId) async {
    final data = await _api.get(
      '/payments/packages',
      query: {'tourismAreaId': tourismAreaId},
    );
    if (data is! List) return null;
    final packages = data.whereType<Map<String, dynamic>>().map(
      SitePackage.fromJson,
    );
    return packages.isEmpty ? null : packages.first;
  }

  /// Mọi vé của tài khoản đang đăng nhập (mọi trạng thái).
  Future<List<SitePass>> passes() async {
    final data = await _api.get('/payments/passes');
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(SitePass.fromJson)
        .toList();
  }

  Future<PaymentOrder> order(String id) async {
    final data = await _api.get('/payments/orders/$id');
    return PaymentOrder.fromJson(asJsonMap(data));
  }

  /// Huỷ đơn PENDING chưa từng có link thanh toán (Pay2S lỗi lúc tạo link),
  /// để khách mua lại được thay vì bị kẹt mãi (QA TC_PAY_04).
  Future<PaymentOrder> cancelOrder(String id) async {
    final data = await _api.post('/payments/orders/$id/cancel');
    return PaymentOrder.fromJson(asJsonMap(data));
  }

  /// Tạo đơn Pay2S cho gói đang bán của địa điểm.
  ///
  /// [idempotencyKey] (UUID) phải giữ nguyên cho cùng một lần mua: gửi lại
  /// sau lỗi mạng thì backend trả đúng đơn cũ thay vì tạo đơn thứ hai.
  ///
  /// Đã có đơn chờ cho địa điểm này (vd. mở link rồi thoát app) → backend
  /// trả 409 kèm id đơn trong câu báo; lấy đơn đó về để khách trả tiếp.
  Future<PaymentOrder> createOrder(
    String tourismAreaId, {
    required String idempotencyKey,
  }) async {
    try {
      final data = await _api.post(
        '/payments/orders',
        body: {'tourismAreaId': tourismAreaId},
        headers: {'Idempotency-Key': idempotencyKey},
      );
      return PaymentOrder.fromJson(asJsonMap(data));
    } on ApiException catch (e) {
      if (e.isNetwork) throw TicketException(e.message, isNetwork: true);
      final pendingId = _pendingOrderId(e);
      if (pendingId != null) return order(pendingId);
      throw _translate(e);
    }
  }

  /// `A PENDING PaymentOrder already exists for this site (<id>)`.
  static String? _pendingOrderId(ApiException e) {
    if (e.statusCode != 409 || !e.message.contains('PENDING')) return null;
    return RegExp(r'\(([0-9a-fA-F-]{36})\)').firstMatch(e.message)?.group(1);
  }

  /// Câu lỗi của backend là tiếng Anh — đổi sang câu cho khách.
  static TicketException _translate(ApiException e) {
    final s = appStrings;
    if (e.code == 'PAY2S_DISABLED' || e.statusCode == 503) {
      return TicketException(s.ticketOnlineDisabled);
    }
    if (e.statusCode == 409 && e.message.contains('SitePass')) {
      return TicketException(s.ticketAlreadyOwned, alreadyOwned: true);
    }
    if (e.statusCode == 404) return TicketException(s.ticketNoPackage);
    if (e.statusCode == 502) return TicketException(s.ticketGatewayError);
    return TicketException(e.message);
  }
}

String? _text(Object? raw) {
  final text = (raw as String?)?.trim();
  return text == null || text.isEmpty ? null : text;
}

DateTime? _date(Object? raw) =>
    raw is String ? DateTime.tryParse(raw)?.toLocal() : null;
