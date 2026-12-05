import 'package:flutter/material.dart';

import '../data/artifact_repository.dart';
import '../data/attraction.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

/// Dòng "Hiện vật ở khu vực … · Tầng …" trên màn Chỉ đường (Project Owner
/// 05/12/2026). Khu vực là điểm tham quan chứa hiện vật; tầng lấy từ
/// `GET /tourism-areas/:id/floors`. Không rõ tầng thì chỉ ghi khu vực.
class ArtifactLocationLine extends StatefulWidget {
  const ArtifactLocationLine({
    super.key,
    required this.attractionId,
    this.tourismAreaId,
    this.fallbackZone,
    this.attractions,
    this.loadFloors,
  });

  final String attractionId;
  final String? tourismAreaId;

  /// Tên khu vực khi không tìm thấy điểm tham quan (vd. `Artifact.zone`).
  final String? fallbackZone;

  /// Danh sách điểm tham quan (test); mặc định lấy từ [ArtifactRepository].
  final List<Attraction>? attractions;

  /// Nguồn tầng (test); mặc định [ArtifactRepository.fetchFloors].
  final Future<List<Floor>> Function(String tourismAreaId)? loadFloors;

  /// "Tầng 1" giữ nguyên; "G" thành "Tầng G".
  static String floorLabel(String name) {
    final trimmed = name.trim();
    return trimmed.toLowerCase().startsWith('tầng') ? trimmed : 'Tầng $trimmed';
  }

  @override
  State<ArtifactLocationLine> createState() => _ArtifactLocationLineState();
}

class _ArtifactLocationLineState extends State<ArtifactLocationLine> {
  Attraction? _attraction;
  Future<List<Floor>>? _floors;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(ArtifactLocationLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attractionId != widget.attractionId ||
        oldWidget.tourismAreaId != widget.tourismAreaId) {
      _resolve();
    }
  }

  void _resolve() {
    _attraction = null;
    _floors = null;
    final list = widget.attractions ?? ArtifactRepository.instance.attractions;
    for (final a in list) {
      if (a.id.toLowerCase() == widget.attractionId.toLowerCase()) {
        _attraction = a;
        break;
      }
    }
    final areaId = widget.tourismAreaId ?? _attraction?.tourismAreaId;
    if (_attraction?.floorId != null && areaId != null) {
      _floors = (widget.loadFloors ?? ArtifactRepository.instance.fetchFloors)(areaId)
          .catchError((Object _) => const <Floor>[]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final zone = _attraction?.name ?? widget.fallbackZone;
    if (zone == null || zone.trim().isEmpty) return const SizedBox.shrink();
    return FutureBuilder<List<Floor>>(
      future: _floors,
      builder: (context, snapshot) {
        final floorId = _attraction?.floorId;
        String? floor;
        for (final f in snapshot.data ?? const <Floor>[]) {
          if (f.id == floorId && f.name.trim().isNotEmpty) {
            floor = ArtifactLocationLine.floorLabel(f.name);
          }
        }
        final l10n = context.l10n;
        return Container(
          width: double.infinity,
          color: AppColors.primary.withValues(alpha: 0.06),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.place_outlined, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  floor == null
                      ? l10n.indoorNavLocationZone(zone)
                      : l10n.indoorNavLocation(zone, floor),
                  key: const ValueKey('artifact-location-line'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
