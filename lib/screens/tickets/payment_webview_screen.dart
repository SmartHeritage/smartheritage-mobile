import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';

/// Trang thanh toán Pay2S mở ngay trong app (WebView) thay vì trình duyệt
/// ngoài — khách không phải rời app rồi tự quay lại.
///
/// Màn này không tự biết đơn đã trả: backend chỉ biết khi Pay2S gọi IPN, và
/// [TicketPurchaseScreen] vẫn hỏi trạng thái đơn trong lúc trang đang mở, đơn
/// PAID/CANCELLED thì nó đóng trang này. Ngoài ra trang tự đóng khi Pay2S
/// chuyển hướng về `redirectUrl` (nhận ra bằng `orderId` = mã đơn).
///
/// Link không phải http(s) (mở app ngân hàng, `intent://` của Android) được
/// chuyển ra ngoài — WebView không tự mở app khác được.
class PaymentWebViewScreen extends StatefulWidget {
  const PaymentWebViewScreen({
    super.key,
    required this.url,
    this.merchantOrderId = '',
  });

  final Uri url;

  /// `orderId` Pay2S gắn vào link chuyển hướng sau khi trả. Rỗng = không dò.
  final String merchantOrderId;

  @override
  State<PaymentWebViewScreen> createState() => _PaymentWebViewScreenState();
}

class _PaymentWebViewScreenState extends State<PaymentWebViewScreen> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onPageStarted: (_) {
            if (mounted && _failed) setState(() => _failed = false);
          },
          onWebResourceError: (error) {
            // Lỗi ảnh/script phụ thì kệ — chỉ báo khi cả trang không tải được.
            if (error.isForMainFrame != false && mounted) {
              setState(() => _failed = true);
            }
          },
          onNavigationRequest: _onNavigation,
        ),
      )
      ..loadRequest(widget.url);
  }

  NavigationDecision _onNavigation(NavigationRequest request) {
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.prevent;
    if (_isReturn(uri)) {
      // Về trang của mình thì khỏi hiện (trang đó không dành cho app) —
      // đóng để màn mua vé hỏi trạng thái đơn ngay. `pop` (không phải
      // `maybePop`) để PopScope không biến nó thành lùi trang.
      Navigator.of(context).pop();
      return NavigationDecision.prevent;
    }
    const inPage = {'http', 'https', 'about', 'data', 'blob'};
    if (inPage.contains(uri.scheme)) return NavigationDecision.navigate;
    _openExternal(request.url);
    return NavigationDecision.prevent;
  }

  bool _isReturn(Uri uri) =>
      widget.merchantOrderId.isNotEmpty &&
      uri.host != widget.url.host &&
      uri.queryParameters['orderId'] == widget.merchantOrderId;

  /// Mở app ngân hàng. `intent://…#Intent;scheme=x;…;end` (Android) đổi về
  /// `x://…`; không mở được thì thử `browser_fallback_url` ngay trong trang.
  Future<void> _openExternal(String raw) async {
    Uri? target = Uri.tryParse(raw);
    Uri? fallback;
    if (raw.startsWith('intent://')) {
      final hash = raw.indexOf('#Intent;');
      final params = <String, String>{};
      if (hash >= 0) {
        for (final part in raw.substring(hash + 8).split(';')) {
          final eq = part.indexOf('=');
          if (eq > 0) {
            params[part.substring(0, eq)] = Uri.decodeComponent(
              part.substring(eq + 1),
            );
          }
        }
      }
      final body = raw.substring(9, hash < 0 ? raw.length : hash);
      final scheme = params['scheme'];
      target = scheme == null ? null : Uri.tryParse('$scheme://$body');
      fallback = Uri.tryParse(params['S.browser_fallback_url'] ?? '');
    }
    var opened = false;
    if (target != null) {
      try {
        opened = await launchUrl(target, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (opened || !mounted) return;
    if (fallback != null && fallback.hasScheme) {
      await _controller.loadRequest(fallback);
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(errorSnackBar(context.l10n.ticketOpenBankAppFailed));
  }

  /// Dự phòng khi trang không chạy tốt trong WebView (vd. cần lưu ảnh QR).
  Future<void> _openInBrowser() async {
    final current = await _controller.currentUrl();
    final url = Uri.tryParse(current ?? '') ?? widget.url;
    var opened = false;
    try {
      opened = await launchUrl(
        url.hasScheme ? url : widget.url,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(errorSnackBar(context.l10n.ticketOpenPayFailed));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: false,
      // Nút back Android lùi trong trang trước, hết lịch sử mới đóng.
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _controller.canGoBack()) {
          await _controller.goBack();
        } else {
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(l10n.ticketPayPageTitle),
          actions: [
            IconButton(
              icon: const Icon(Icons.open_in_new),
              tooltip: l10n.ticketOpenInBrowser,
              onPressed: _openInBrowser,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(2),
            child: _progress < 100
                ? LinearProgressIndicator(value: _progress / 100, minHeight: 2)
                : const SizedBox(height: 2),
          ),
        ),
        body: _failed
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.cloud_off_outlined,
                        size: 40,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.ticketPayPageError,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        // Trang đầu chưa tải được thì reload chỉ nạp lại trang trống.
                        onPressed: () => _controller.loadRequest(widget.url),
                        child: Text(l10n.retry),
                      ),
                    ],
                  ),
                ),
              )
            : WebViewWidget(controller: _controller),
      ),
    );
  }
}
