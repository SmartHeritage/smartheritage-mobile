import 'package:flutter/material.dart';

import '../../data/artifact_repository.dart';
import '../../data/qr_scan_repository.dart';
import '../../l10n/l10n.dart';
import '../../services/api_client.dart';
import '../../services/qr_code.dart';
import '../../state/auth_state.dart';
import '../../state/visit_history_state.dart';
import '../../widgets/ticket_required_sheet.dart';
import '../artifact/artifact_detail_screen.dart';
import '../auth/login_screen.dart';
import '../tickets/tickets_screen.dart';

/// Kết cục một lần xử lý mã QR hiện vật.
enum QrFlowOutcome {
  /// Backend cho phép — đã mở trang hiện vật.
  opened,

  /// Mã không chứa id hiện vật hợp lệ (hoặc backend trả 400).
  invalid,

  /// Khách chưa đăng nhập và huỷ màn đăng nhập.
  loginCancelled,

  /// Hiện vật không tồn tại / chưa PUBLISHED (404).
  notFound,

  /// Địa điểm cần vé mà tài khoản chưa có vé (403) — đã mời mua vé.
  ticketRequired,

  /// Mất mạng / lỗi máy chủ và khách không thử lại.
  failed,
}

/// Luồng quét QR hiện vật (2026-12-02): đọc id → bắt đăng nhập → hỏi backend
/// `POST /scans/qr` → CHỈ mở trang hiện vật khi backend cho phép, dùng đúng
/// bản hiện vật backend trả về.
///
/// Không tự quyết quyền xem ở app: vé/SitePass do backend kiểm
/// (`areaAccess.requireExperience`), app chỉ dịch kết quả thành giao diện:
/// 403 → mời mua vé của địa điểm chứa hiện vật; 404 → không tìm thấy; 401 →
/// đăng nhập lại; mạng/5xx → báo lỗi kèm "Thử lại".
///
/// [replace] thay route hiện tại (màn quét) bằng trang hiện vật. [busy] bật
/// trong lúc chờ backend để màn quét hiện vòng chờ.
Future<QrFlowOutcome> openArtifactFromQr(
  BuildContext context,
  String raw, {
  bool replace = false,
  ValueNotifier<bool>? busy,
}) async {
  final id = artifactIdFromQr(raw);
  if (id == null) return QrFlowOutcome.invalid;

  final navigator = Navigator.of(context);
  if (!await AuthController.ensureLoggedIn(context)) {
    return QrFlowOutcome.loginCancelled;
  }

  var reloggedIn = false;
  while (true) {
    if (!context.mounted) return QrFlowOutcome.failed;
    final QrScanResult result;
    busy?.value = true;
    try {
      result = await QrScanRepository.instance.record(
        id,
        language: ArtifactRepository.instance.language,
      );
    } on ApiException catch (e) {
      busy?.value = false;
      if (!context.mounted) return QrFlowOutcome.failed;
      final l10n = context.l10n;
      switch (e.statusCode) {
        case 401:
          // ApiClient đã thử làm mới phiên mà vẫn 401 → phiên chết. Cho đăng
          // nhập lại đúng một lần rồi gửi lại.
          if (reloggedIn) return QrFlowOutcome.loginCancelled;
          reloggedIn = true;
          // Phiên hỏng mà app vẫn tưởng đang đăng nhập (vd. không có refresh
          // token) thì ensureLoggedIn sẽ cho qua — mở thẳng màn đăng nhập.
          final ok = AuthController.instance.isLoggedIn
              ? await navigator.push<bool>(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    ) ??
                    false
              : await AuthController.ensureLoggedIn(context);
          if (!ok) return QrFlowOutcome.loginCancelled;
          continue;
        case 403:
          await _offerTicket(context, id);
          return QrFlowOutcome.ticketRequired;
        case 404:
          await _showMessage(context, l10n.qrNotFound);
          return QrFlowOutcome.notFound;
        case 400:
          await _showMessage(context, l10n.qrNotOurs);
          return QrFlowOutcome.invalid;
      }
      // Mất mạng, timeout, 5xx hay lỗi lạ: cho thử lại.
      final message = e.isNetwork
          ? l10n.qrNetworkError
          : (e.statusCode ?? 0) >= 500
          ? l10n.qrServerError
          : e.message;
      if (!context.mounted) return QrFlowOutcome.failed;
      if (await _askRetry(context, message)) continue;
      return QrFlowOutcome.failed;
    }
    busy?.value = false;

    final artifact = ArtifactRepository.instance.artifactFromJson(
      result.artifact,
    );
    // Backend đã ghi lượt quét (visits, source 'qr'); chèn vào lịch sử trên
    // máy để màn Lịch sử thấy ngay.
    VisitHistoryController.instance.recordBeaconVisit(artifact);
    final route = MaterialPageRoute<void>(
      builder: (_) => ArtifactDetailScreen(artifact: artifact),
    );
    if (replace) {
      navigator.pushReplacement(route);
    } else {
      navigator.push(route);
    }
    return QrFlowOutcome.opened;
  }
}

/// Mời mua vé của địa điểm chứa hiện vật [artifactId]. Biết được địa điểm
/// (qua điểm tham quan trong danh mục) thì mở thẳng màn mua của nó; không thì
/// dùng cách đoán của sheet beacon ([openTicketsForLockedBeacon]).
Future<void> _offerTicket(BuildContext context, String artifactId) async {
  final buy = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => const TicketRequiredSheet(),
  );
  if (buy != true || !context.mounted) return;
  final area = ArtifactRepository.instance.areaOfArtifact(artifactId);
  if (area != null) {
    await openTicketPurchase(context, area);
  } else {
    await openTicketsForLockedBeacon(context);
  }
}

Future<void> _showMessage(BuildContext context, String message) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(dialogContext.l10n.qrScanAgain),
        ),
      ],
    ),
  );
}

Future<bool> _askRetry(BuildContext context, String message) async {
  final retry = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(dialogContext.l10n.qrScanAgain),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(dialogContext.l10n.retry),
        ),
      ],
    ),
  );
  return retry ?? false;
}
