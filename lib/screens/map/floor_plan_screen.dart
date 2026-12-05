import 'package:flutter/material.dart';

import '../../data/artifact_repository.dart';
import '../../data/attraction.dart';
import '../../data/mock_data.dart' show Artifact;
import '../../l10n/l10n.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../artifact/artifact_detail_screen.dart';
import '../navigation/indoor_navigation_screen.dart';

/// Sơ đồ tầng của một điểm tham quan trong nhà (`GET /attractions/:id/map`).
///
/// Vị trí hiện vật và beacon là tỉ lệ 0..1 trên ảnh sơ đồ, nên phải biết tỉ lệ
/// khung ảnh thật trước khi đặt ghim — không thì ghim lệch khi ảnh co giãn.
class FloorPlanScreen extends StatefulWidget {
  const FloorPlanScreen({super.key, required this.attraction});

  final Attraction attraction;

  @override
  State<FloorPlanScreen> createState() => _FloorPlanScreenState();
}

class _FloorPlanScreenState extends State<FloorPlanScreen> {
  late Future<AttractionMap> _map;
  double? _aspectRatio;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _map = ArtifactRepository.instance.fetchAttractionMap(widget.attraction.id);
    _map.then((m) => _resolveImage(m.attraction.floorPlanUrl), onError: (_) {});
  }

  void _resolveImage(String? url) {
    if (!mounted) return;
    if (url == null) {
      // Không có ảnh sơ đồ thì không có gì để đọc kích thước — báo "chưa có
      // sơ đồ" thay vì để vòng chờ quay mãi.
      setState(() => _aspectRatio = -1);
      return;
    }
    _stream = NetworkImage(url).resolve(ImageConfiguration.empty);
    _listener = ImageStreamListener(
      (info, _) {
        if (!mounted) return;
        setState(() => _aspectRatio = info.image.width / info.image.height);
      },
      onError: (_, _) {
        if (mounted) setState(() => _aspectRatio = -1);
      },
    );
    _stream!.addListener(_listener!);
  }

  @override
  void dispose() {
    if (_listener != null) _stream?.removeListener(_listener!);
    super.dispose();
  }

  /// Bấm ghim hiện vật: chọn xem chi tiết hay chỉ đường tới hiện vật đó.
  Future<void> _showArtifactActions(Artifact artifact) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                artifact.name,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          Navigator.of(sheetContext).pop('directions'),
                      icon: const Icon(Icons.directions_walk, size: 19),
                      label: Text(sheetContext.l10n.mapDirections),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.of(sheetContext).pop('details'),
                      icon: const Icon(Icons.info_outline, size: 19),
                      label: Text(sheetContext.l10n.details),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'details':
        await openArtifactDetail(context, artifact);
      case 'directions':
        await openIndoorNavigation(context, artifact);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.attraction.name)),
      body: FutureBuilder<AttractionMap>(
        future: _map,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final error = snapshot.error;
            return _Message(
              text: error is ApiException
                  ? error.message
                  : context.l10n.mapPlanLoadFailed,
              onRetry: () => setState(_load),
            );
          }
          final map = snapshot.data;
          if (map != null && map.attraction.floorPlanUrl == null) {
            return _Message(text: context.l10n.mapAttractionNoPlan);
          }
          final ratio = _aspectRatio;
          if (map == null || ratio == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final url = map.attraction.floorPlanUrl;
          if (url == null || ratio <= 0) {
            return _Message(text: context.l10n.mapAttractionNoPlan);
          }
          return InteractiveViewer(
            maxScale: 5,
            child: Center(
              child: AspectRatio(
                aspectRatio: ratio,
                child: LayoutBuilder(
                  builder: (context, box) => Stack(
                    children: [
                      Positioned.fill(
                        child: Image.network(url, fit: BoxFit.fill),
                      ),
                      for (final m in map.markers)
                        Positioned(
                          left: m.x * box.maxWidth - 18,
                          top: m.y * box.maxHeight - 18,
                          child: _MarkerDot(
                            marker: m,
                            onTap: m.artifact == null
                                ? null
                                : () => _showArtifactActions(m.artifact!),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MarkerDot extends StatelessWidget {
  const _MarkerDot({required this.marker, this.onTap});

  final FloorPlanMarker marker;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final beacon = marker.isBeacon;
    return Tooltip(
      message: marker.name,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: beacon ? Colors.white : AppColors.primary,
            shape: BoxShape.circle,
            border: Border.all(
              color: beacon ? AppColors.accent : Colors.white,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            beacon ? Icons.bluetooth : Icons.museum_outlined,
            size: 18,
            color: beacon ? AppColors.accent : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onRetry, child: Text(context.l10n.retry)),
            ],
          ],
        ),
      ),
    );
  }
}
