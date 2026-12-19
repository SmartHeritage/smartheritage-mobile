import 'package:flutter/material.dart';

import '../../data/artifact_repository.dart';
import '../../data/catalog_search.dart';
import '../../data/attraction.dart';
import '../../data/mock_data.dart';
import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/artifact_location_line.dart';
import '../../widgets/artifact_widgets.dart';
import '../../widgets/catalog_status_view.dart';
import 'indoor_navigation_screen.dart';

/// Tính năng "Chỉ đường" riêng (Project Owner 05/12/2026: "chỉ đường sẽ là 1
/// tính năng riêng cho dễ tìm"). Khách tìm, chọn hiện vật — mỗi dòng ghi sẵn
/// khu vực và tầng — rồi mở [IndoorNavigationScreen] như nút "Chỉ đường" trên
/// bản đồ (cùng [openIndoorNavigation]: bắt đăng nhập, khoá tuyến khi chưa có
/// gói). Chỉ liệt kê hiện vật đã gắn điểm tham quan, vì không có điểm tham quan
/// thì không có sơ đồ để vẽ đường.
class DirectionsScreen extends StatefulWidget {
  const DirectionsScreen({
    super.key,
    this.artifacts,
    this.attractions,
    this.areas,
    this.loadFloors,
    this.onPick,
  });

  /// Nguồn dữ liệu (test); mặc định lấy từ [ArtifactRepository].
  final List<Artifact>? artifacts;
  final List<Attraction>? attractions;
  final List<TourismArea>? areas;
  final Future<List<Floor>> Function(String tourismAreaId)? loadFloors;

  /// Khi chọn hiện vật (test); mặc định [openIndoorNavigation].
  final void Function(BuildContext context, Artifact artifact)? onPick;

  @override
  State<DirectionsScreen> createState() => _DirectionsScreenState();
}

class _DirectionsScreenState extends State<DirectionsScreen> {
  final _search = TextEditingController();
  final Map<String, List<Floor>> _floors = {};
  final Set<String> _floorRequests = {};
  String _query = '';

  bool get _usesRepository => widget.artifacts == null;

  @override
  void initState() {
    super.initState();
    if (_usesRepository) ArtifactRepository.instance.ensureLoaded();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Attraction? _attractionOf(Artifact artifact, List<Attraction> attractions) {
    final id = artifact.attractionId?.toLowerCase();
    if (id == null) return null;
    for (final a in attractions) {
      if (a.id.toLowerCase() == id) return a;
    }
    return null;
  }

  /// Tên tầng của khu vực; chưa có thì tải danh sách tầng của địa điểm một lần.
  String? _floorOf(Attraction? attraction) {
    final areaId = attraction?.tourismAreaId;
    final floorId = attraction?.floorId;
    if (areaId == null || floorId == null) return null;
    final floors = _floors[areaId];
    if (floors == null) {
      if (_floorRequests.add(areaId)) {
        (widget.loadFloors ?? ArtifactRepository.instance.fetchFloors)(areaId)
            .catchError((Object _) => const <Floor>[])
            .then((list) {
          if (mounted) setState(() => _floors[areaId] = list);
        });
      }
      return null;
    }
    for (final f in floors) {
      if (f.id == floorId && f.name.trim().isNotEmpty) {
        return ArtifactLocationLine.floorLabel(f.name);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final body = _usesRepository
        ? ListenableBuilder(
            listenable: ArtifactRepository.instance,
            builder: (context, _) => _buildBody(context),
          )
        : _buildBody(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.directionsTitle)),
      body: body,
    );
  }

  Widget _buildBody(BuildContext context) {
    final repo = ArtifactRepository.instance;
    final l10n = context.l10n;
    final attractions = widget.attractions ?? repo.attractions;
    final areas = widget.areas ?? repo.tourismAreas;
    final all = (widget.artifacts ?? repo.artifacts)
        .where((a) => (a.attractionId ?? '').isNotEmpty)
        .toList();
    final q = catalogSearchKey(_query.trim());

    // Gom theo địa điểm, giữ thứ tự danh sách địa điểm; hiện vật không rõ địa
    // điểm xếp cuối, không có tiêu đề nhóm.
    final groups = <String?, List<(Artifact, Attraction?)>>{};
    for (final artifact in all) {
      final attraction = _attractionOf(artifact, attractions);
      final zone = attraction?.name ?? artifact.zone;
      if (q.isNotEmpty &&
          !catalogSearchKey(artifact.name).contains(q) &&
          !catalogSearchKey(zone).contains(q)) {
        continue;
      }
      groups.putIfAbsent(attraction?.tourismAreaId, () => []).add((artifact, attraction));
    }
    final order = [
      for (final area in areas)
        if (groups.containsKey(area.id)) area.id,
      for (final key in groups.keys)
        if (!areas.any((a) => a.id == key)) key,
    ];

    final children = <Widget>[
      Text(
        l10n.directionsHint,
        style: const TextStyle(fontSize: 14, height: 1.45, color: AppColors.textSecondary),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _search,
        textInputAction: TextInputAction.search,
        onChanged: (value) => setState(() => _query = value),
        decoration: InputDecoration(
          hintText: l10n.directionsSearchHint,
          prefixIcon: const Icon(Icons.search),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
      const SizedBox(height: 16),
    ];

    if (_usesRepository && CatalogStatusView.shouldShow(repo)) {
      children.add(CatalogStatusView(repository: repo));
    } else if (all.isEmpty || order.isEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Text(
          all.isEmpty ? l10n.directionsEmpty : l10n.directionsNoResults,
          key: const ValueKey('directions-empty'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: AppColors.textSecondary),
        ),
      ));
    } else {
      for (final key in order) {
        String? areaName;
        for (final area in areas) {
          if (area.id == key) areaName = area.name;
        }
        if (areaName != null) {
          children
            ..add(SectionHeader(title: areaName))
            ..add(const SizedBox(height: 10));
        }
        for (final (artifact, attraction) in groups[key]!) {
          children
            ..add(_DirectionsTile(
              artifact: artifact,
              zone: attraction?.name ?? artifact.zone,
              floor: _floorOf(attraction),
              onTap: () => (widget.onPick ?? _open)(context, artifact),
            ))
            ..add(const SizedBox(height: 10));
        }
        children.add(const SizedBox(height: 8));
      }
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + MediaQuery.paddingOf(context).bottom),
      children: children,
    );
  }

  static void _open(BuildContext context, Artifact artifact) {
    openIndoorNavigation(context, artifact);
  }
}

/// Một hiện vật: ảnh, tên, "Khu vực … · Tầng …" và biểu tượng đi bộ.
class _DirectionsTile extends StatelessWidget {
  const _DirectionsTile({
    required this.artifact,
    required this.zone,
    required this.floor,
    required this.onTap,
  });

  final Artifact artifact;
  final String zone;
  final String? floor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final location = zone.trim().isEmpty
        ? null
        : floor == null
            ? l10n.indoorNavLocationZone(zone)
            : l10n.indoorNavLocation(zone, floor!);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            ArtifactThumb(artifact: artifact, size: 56, radius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    artifact.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (location != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      location,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.directions_walk, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}

/// Thẻ lối vào tính năng Chỉ đường, đặt dưới lưới tính năng của Trang chủ V2.
class DirectionsEntryCard extends StatelessWidget {
  const DirectionsEntryCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const ValueKey('directions-entry'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const DirectionsScreen()),
        ),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceTint,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.directions_walk, color: AppColors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.directionsEntryTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.directionsEntrySubtitle,
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
