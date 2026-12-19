import 'dart:async';

import 'package:flutter/material.dart';

import '../data/artifact_repository.dart';
import '../data/beacon_repository.dart';
import '../data/mock_data.dart';
import '../data/tour_progress_repository.dart';
import '../l10n/l10n.dart';
import '../screens/artifact/artifact_detail_screen.dart';
import '../state/auth_state.dart';
import '../state/beacon_scan_state.dart';
import '../state/tour_progress_state.dart';
import '../state/visit_history_state.dart';
import '../theme/app_theme.dart';
import 'artifact_widgets.dart';
import 'beacon_choice_sheet.dart';

/// Thẻ tiến độ tham quan điểm nổi bật trên màn hình chính Home V2 (M1).
///
/// Chỉ hiện khi khách đã đăng nhập, `tourismAreaId != null` và
/// `highlightTotal > 0`; ngược lại ẩn hẳn (`SizedBox.shrink()`), không để lại
/// khoảng trống hay thẻ rỗng.
class TourProgressSection extends StatelessWidget {
  const TourProgressSection({super.key, required this.padding});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        TourProgressController.instance,
        AuthController.instance,
      ]),
      builder: (context, _) {
        if (!AuthController.instance.isLoggedIn) {
          return const SizedBox.shrink();
        }
        final progress = TourProgressController.instance.progress;
        if (progress == null || !progress.isVisible) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: padding,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TourProgressCard(
              progress: progress,
              onTap: () => showTourHighlightsSheet(context, progress),
            ),
          ),
        );
      },
    );
  }
}

/// Thẻ hiển thị tiến độ điểm nổi bật (M1). Không dùng câu chữ thúc ép (BR-TOUR-08).
class TourProgressCard extends StatelessWidget {
  const TourProgressCard({
    super.key,
    required this.progress,
    required this.onTap,
  });

  final TourProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final completed = progress.isCompleted;
    final accentColor = completed ? AppColors.success : AppColors.primary;
    final title = completed
        ? l10n.tourProgressCompleted
        : l10n.tourProgressCount(
            progress.highlightVisited,
            progress.highlightTotal,
          );

    return Material(
      key: const ValueKey('tour-progress-card'),
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.28),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: completed
                      ? AppColors.success.withValues(alpha: 0.12)
                      : AppColors.surfaceTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  completed
                      ? Icons.verified_rounded
                      : Icons.auto_awesome_rounded,
                  color: accentColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (progress.tourismAreaName != null) ...[
                      Text(
                        progress.tourismAreaName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress.ratio,
                        minHeight: 6,
                        backgroundColor: AppColors.surfaceTint,
                        valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mở bottom sheet danh sách điểm nổi bật (M1): bấm một dòng thì mở chi tiết
/// hiện vật với `autoplayAudio: false`.
Future<void> showTourHighlightsSheet(
  BuildContext context,
  TourProgress progress,
) async {
  final picked = await showModalBottomSheet<TourHighlightItem>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => TourHighlightsSheet(progress: progress),
  );
  if (picked == null || !context.mounted) return;
  final artifact = _resolveHighlightArtifact(picked);
  await openArtifactDetail(context, artifact, autoplayAudio: false);
}

Artifact _resolveHighlightArtifact(TourHighlightItem item) {
  final cached = ArtifactRepository.instance.tryById(item.artifactId);
  if (cached != null) return cached;
  return Artifact.fromJson({
    'id': item.artifactId,
    'name': item.name,
    'imageUrl': item.imageUrl,
    'attractionId': item.attractionId,
    'zone': item.attractionName,
    'isHighlight': true,
  });
}

/// Bottom sheet danh sách điểm nổi bật (M1): ✓ cho điểm đã xem, ☆ cho điểm
/// chưa xem, kèm tên phòng (`attractionName`).
class TourHighlightsSheet extends StatelessWidget {
  const TourHighlightsSheet({super.key, required this.progress});

  final TourProgress progress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.75;
    return ConstrainedBox(
      key: const ValueKey('tour-highlights-sheet'),
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.tourHighlightsSheetTitle,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (progress.tourismAreaName != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            progress.tourismAreaName!,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      l10n.tourHighlightsSheetSubtitle(
                        progress.highlightVisited,
                        progress.highlightTotal,
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: progress.highlights.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = progress.highlights[index];
                    return _HighlightRowTile(
                      item: item,
                      onTap: () => Navigator.of(context).pop(item),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HighlightRowTile extends StatelessWidget {
  const _HighlightRowTile({required this.item, required this.onTap});

  final TourHighlightItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final artifact = _resolveHighlightArtifact(item);
    final visited = item.visited;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('highlight-item-${item.artifactId}'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: visited
                  ? AppColors.success.withValues(alpha: 0.35)
                  : AppColors.divider,
            ),
          ),
          child: Row(
            children: [
              ArtifactThumb(artifact: artifact, size: 48, radius: 12),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (item.attractionName.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        item.attractionName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: visited
                      ? AppColors.success.withValues(alpha: 0.14)
                      : AppColors.surfaceTint,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  visited ? '✓' : '☆',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: visited ? AppColors.success : AppColors.accent,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thẻ "Bạn đang ở gần…" đặt ngay dưới thẻ tiến độ trên Home V2 (M2).
///
/// Nghe [BeaconScanController] và [ArtifactRepository]; tự ẩn khi tắt quét
/// hoặc vùng `currentZone` đã cũ quá `awayThreshold` (60 giây).
class NearbyBeaconSection extends StatelessWidget {
  const NearbyBeaconSection({super.key, required this.padding});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scan = BeaconScanController.instance;
    final repo = ArtifactRepository.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([scan, repo]),
      builder: (context, _) {
        if (!scan.isScanning) return const SizedBox.shrink();
        final zone = scan.currentZone;
        if (zone == null) return const SizedBox.shrink();
        final artifacts = [
          for (final id in zone.artifactIds) ?repo.tryById(id),
        ];
        if (artifacts.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: padding,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: NearbyBeaconCard(
              zone: zone,
              artifacts: artifacts,
              onTap: () => _handleNearbyTap(context, artifacts),
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleNearbyTap(
    BuildContext context,
    List<Artifact> artifacts,
  ) async {
    if (artifacts.length == 1) {
      await openArtifactDetail(
        context,
        artifacts.single,
        autoplayAudio: false,
      );
      return;
    }
    final picked = await showModalBottomSheet<Artifact>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => BeaconChoiceSheet(artifacts: artifacts),
    );
    if (picked == null || !context.mounted) return;
    BeaconScanController.instance.reportChoice(picked);
    unawaited(TourProgressController.instance.markSeenToday(picked.id));
    unawaited(VisitHistoryController.instance.recordBeaconVisit(picked));
    await openArtifactDetail(context, picked, autoplayAudio: false);
  }
}

/// Thẻ hiển thị vùng Beacon gần nhất của khách (M2).
class NearbyBeaconCard extends StatelessWidget {
  const NearbyBeaconCard({
    super.key,
    required this.zone,
    required this.artifacts,
    required this.onTap,
  });

  final BeaconCandidate zone;
  final List<Artifact> artifacts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final beaconName = beaconDisplayName(context, zone);
    final label = artifacts.length == 1
        ? l10n.tourNearbySingle(artifacts.single.name)
        : l10n.tourNearbyZone(beaconName, artifacts.length);

    return Material(
      key: const ValueKey('nearby-beacon-card'),
      color: AppColors.surfaceTint,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.bluetooth_connected_rounded,
                size: 20,
                color: AppColors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tên hiển thị của vùng beacon; rơi về chuỗi dự phòng đã dịch nếu trống.
String beaconDisplayName(BuildContext context, BeaconCandidate? zone) {
  final name = zone?.name?.trim();
  if (name != null && name.isNotEmpty) return name;
  return context.l10n.indoorNavCheckpointFallback;
}

/// Banner nhỏ, nổi, không chặn màn hình khi khách quay lại hiện vật/vùng đã
/// xem trong ngày (M3). Tự ẩn sau đúng 6 giây.
void showBeaconRescanBanner(
  BuildContext context, {
  required String message,
  required String actionLabel,
  required VoidCallback onAction,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('beacon-rescan-banner'),
        duration: const Duration(seconds: 6),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.primaryDark,
        padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            const Icon(
              Icons.bluetooth_connected_rounded,
              color: AppColors.mint,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                messenger.hideCurrentSnackBar();
                onAction();
              },
              style: TextButton.styleFrom(
                foregroundColor: AppColors.mint,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 36),
                textStyle: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
}
