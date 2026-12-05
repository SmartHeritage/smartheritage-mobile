import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../l10n/l10n.dart';
import '../../services/qr_code.dart';
import '../../theme/app_theme.dart';
import 'qr_artifact_flow.dart';

/// Quét mã QR đặt cạnh hiện vật → hỏi backend (`POST /scans/qr`) → mở trang
/// hiện vật khi backend cho phép.
///
/// Mã phải chứa id hiện vật (xem [artifactIdFromQr]); mã lạ thì báo và quét
/// tiếp, không đóng màn. Phần đăng nhập, vé, không tìm thấy, lỗi mạng nằm ở
/// [openArtifactFromQr]. Backend ghi lượt quét vào lịch sử tài khoản
/// (`visits`, nguồn `qr`).
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );

  /// Đang xử lý một mã — bỏ qua các khung hình sau.
  bool _handled = false;

  /// Đang chờ backend trả lời.
  final _busy = ValueNotifier(false);

  /// Mã lạ vừa báo — camera đọc cùng một mã nhiều lần mỗi giây, báo một lần.
  String? _lastUnknown;

  /// Mã vừa xử lý mà không mở được (không tìm thấy, cần vé, khách bỏ qua…):
  /// camera vẫn đang chĩa vào nó, nên bỏ qua một lúc để khỏi bật lại hộp
  /// thoại ngay lập tức.
  String? _cooldownRaw;
  DateTime? _cooldownUntil;
  static const _cooldown = Duration(seconds: 4);

  @override
  void dispose() {
    _controller.dispose();
    _busy.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null) continue;
      final until = _cooldownUntil;
      if (raw == _cooldownRaw &&
          until != null &&
          DateTime.now().isBefore(until)) {
        continue;
      }
      if (artifactIdFromQr(raw) != null) {
        _handle(raw);
        return;
      }
      if (raw != _lastUnknown) {
        _lastUnknown = raw;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(errorSnackBar(context.l10n.qrNotOurs));
      }
    }
  }

  Future<void> _handle(String raw) async {
    _handled = true;
    await _controller.stop();
    if (!mounted) return;
    // Thay màn quét: bấm back từ trang hiện vật về thẳng nơi đã mở máy quét.
    final outcome = await openArtifactFromQr(
      context,
      raw,
      replace: true,
      busy: _busy,
    );
    if (outcome == QrFlowOutcome.opened || !mounted) return;
    _cooldownRaw = raw;
    _cooldownUntil = DateTime.now().add(_cooldown);
    _handled = false;
    await _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(context.l10n.scanQrTitle),
        actions: [
          ValueListenableBuilder(
            valueListenable: _controller,
            builder: (context, state, _) => IconButton(
              tooltip: context.l10n.qrTorch,
              onPressed: state.torchState == TorchState.unavailable
                  ? null
                  : _controller.toggleTorch,
              icon: Icon(
                state.torchState == TorchState.on
                    ? Icons.flash_on
                    : Icons.flash_off,
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => _CameraError(error: error),
          ),
          const _ScanFrame(),
          ValueListenableBuilder(
            valueListenable: _busy,
            builder: (context, busy, _) => busy
                ? ColoredBox(
                    color: Colors.black54,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(color: Colors.white),
                          const SizedBox(height: 14),
                          Text(
                            context.l10n.qrChecking,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Khung ngắm ở giữa + lời hướng dẫn.
class _ScanFrame extends StatelessWidget {
  const _ScanFrame();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white, width: 3),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                context.l10n.qrAimHint,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 14.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.error});

  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                size: 48,
                color: Colors.white70,
              ),
              const SizedBox(height: 12),
              Text(
                denied
                    ? context.l10n.qrCameraDenied
                    : context.l10n.qrCameraFailed,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54),
                ),
                onPressed: () => Navigator.of(context).maybePop(),
                child: Text(context.l10n.close),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
