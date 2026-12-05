import 'package:flutter/material.dart';

import '../data/artifact_repository.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

/// Ô trạng thái của danh mục hiện vật khi KHÔNG có hiện vật nào để vẽ: đang
/// tải, lỗi (kèm "Thử lại") hoặc backend chưa có hiện vật nào.
///
/// Danh mục không còn dữ liệu mock (2026-12-02), nên trang chủ/tìm kiếm phải
/// nói rõ vì sao trống thay vì im lặng. Dùng [shouldShow] để biết có cần vẽ.
class CatalogStatusView extends StatelessWidget {
  const CatalogStatusView({super.key, required this.repository});

  final ArtifactRepository repository;

  /// Danh mục trống và đã (hoặc đang) hỏi backend.
  static bool shouldShow(ArtifactRepository repo) =>
      repo.artifacts.isEmpty && repo.status != ArtifactLoadStatus.idle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final repo = repository;
    return switch (repo.status) {
      ArtifactLoadStatus.loading => const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      ),
      ArtifactLoadStatus.error => _Panel(
        icon: Icons.cloud_off,
        title: l10n.catalogLoadFailed,
        message: repo.lastError,
        action: ElevatedButton.icon(
          key: const ValueKey('catalog-retry'),
          onPressed: repo.refresh,
          icon: const Icon(Icons.refresh, size: 20),
          label: Text(l10n.retry),
        ),
      ),
      ArtifactLoadStatus.empty => _Panel(
        icon: Icons.museum_outlined,
        title: l10n.catalogEmpty,
      ),
      ArtifactLoadStatus.idle ||
      ArtifactLoadStatus.success => const SizedBox.shrink(),
    };
  }
}

/// Dải nhỏ báo lần tải lại vừa hỏng nhưng vẫn đang xem danh sách thật đã tải
/// trước đó — kèm nút thử lại.
class CatalogStaleBanner extends StatelessWidget {
  const CatalogStaleBanner({super.key, required this.repository});

  final ArtifactRepository repository;

  static bool shouldShow(ArtifactRepository repo) =>
      repo.status == ArtifactLoadStatus.error && repo.artifacts.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              repository.isOffline
                  ? context.l10n.homeOffline
                  : context.l10n.catalogStale,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: repository.refresh,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              context.l10n.retry,
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.surfaceTint,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 32, color: AppColors.accent),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          if (message != null && message!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}
