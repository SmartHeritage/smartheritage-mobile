import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/artifact_repository.dart';
import '../../data/attraction.dart';
import '../../data/mock_data.dart' show Artifact;
import '../../data/navigation_models.dart';
import '../../l10n/l10n.dart';
import '../../services/checkpoint_stabilizer.dart';
import '../../state/auth_state.dart';
import '../../state/beacon_scan_state.dart';
import '../../state/navigation_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/artifact_location_line.dart';
import '../../widgets/ticket_required_sheet.dart';
import '../auth/login_screen.dart';
import '../tickets/tickets_screen.dart';
import 'plan_geometry.dart';

/// "Chỉ đường" tới [artifact]: bắt đăng nhập rồi mở [IndoorNavigationScreen]
/// trên sơ đồ điểm tham quan chứa hiện vật. Đích luôn là hiện vật.
///
/// Trả `false` khi không mở (không rõ điểm tham quan, khách huỷ đăng nhập).
Future<bool> openIndoorNavigation(BuildContext context, Artifact artifact) async {
  final attractionId = artifact.attractionId;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (attractionId == null || attractionId.isEmpty) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.l10n.indoorNavUnknownPlace)));
    return false;
  }
  final navigator = Navigator.of(context);
  if (!await AuthController.ensureLoggedIn(context)) return false;
  await navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => IndoorNavigationScreen(
        artifact: artifact,
        attractionId: attractionId,
        tourismAreaId: ArtifactRepository.instance.areaIdOf(attractionId),
      ),
    ),
  );
  return true;
}

/// Màn chỉ đường trong nhà: vẽ tuyến backend trả về lên ảnh sơ đồ của điểm
/// tham quan, cùng bố cục với FloorPlanScreen (InteractiveViewer → AspectRatio
/// → LayoutBuilder → Stack) để tuyến và ghim khớp ảnh ở mọi mức phóng.
class IndoorNavigationScreen extends StatefulWidget {
  const IndoorNavigationScreen({
    super.key,
    required this.artifact,
    required this.attractionId,
    this.tourismAreaId,
    this.controller,
    this.scanner,
    this.stabilizerConfig = const CheckpointStabilizerConfig(),
    this.debugPlanAspectRatio,
  });

  final Artifact artifact;
  final String attractionId;
  final String? tourismAreaId;

  /// Bộ điều phối dựng sẵn (test); mặc định tạo mới theo hiện vật.
  final NavigationController? controller;

  /// Nguồn nhịp quét beacon; mặc định [BeaconScanController.instance].
  final BeaconScanController? scanner;
  final CheckpointStabilizerConfig stabilizerConfig;

  /// Bỏ qua bước đọc kích thước ảnh sơ đồ qua mạng (widget test).
  @visibleForTesting
  final double? debugPlanAspectRatio;

  @override
  State<IndoorNavigationScreen> createState() => _IndoorNavigationScreenState();
}

class _IndoorNavigationScreenState extends State<IndoorNavigationScreen> {
  late final NavigationController _nav;
  late final bool _ownsController;
  BeaconScanController get _scanner =>
      widget.scanner ?? BeaconScanController.instance;

  double? _aspectRatio;
  String? _resolvedUrl;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  bool _pickOnPlan = false;
  bool _showPicker = true;
  bool _offeredTicket = false;
  bool _askedLogin = false;
  String? _scanError;

  CheckpointStabilizer? _stabilizer;
  String? _stabilizerGraph;
  String? _dismissedCheckpoint;
  StreamSubscription<BeaconSightingBatch>? _sightingSub;
  Timer? _staleTimer;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _nav =
        widget.controller ??
        NavigationController(
          attractionId: widget.attractionId,
          artifactId: widget.artifact.id,
          tourismAreaId: widget.tourismAreaId,
        );
    _aspectRatio = widget.debugPlanAspectRatio;
    _nav.addListener(_onNavChanged);
    _scanner.addListener(_onScannerChanged);
    _sightingSub = _scanner.sightings.listen(_onSightings);
    _staleTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_stabilizer?.tick(DateTime.now()) ?? false) setState(() {});
    });
    _sync();
    // Tải sau khung đầu: notify trong initState sẽ gọi setState quá sớm.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _nav.status == NavigationStatus.idle) _nav.load();
    });
  }

  @override
  void dispose() {
    _staleTimer?.cancel();
    _sightingSub?.cancel();
    _scanner.removeListener(_onScannerChanged);
    _nav.removeListener(_onNavChanged);
    if (_ownsController) _nav.dispose();
    if (_listener != null) _stream?.removeListener(_listener!);
    super.dispose();
  }

  void _onScannerChanged() {
    if (mounted) setState(() {});
  }

  void _onNavChanged() {
    if (!mounted) return;
    _sync();
    setState(() {});
  }

  /// Đồng bộ phần phụ thuộc đồ thị/sơ đồ (bộ ổn định mốc, ảnh sơ đồ) và mở
  /// sheet vé/đăng nhập đúng một lần cho mỗi lần gặp lỗi.
  void _sync() {
    final graph = _nav.graph;
    final graphKey = graph == null ? null : '${graph.graphId}@${graph.version}';
    if (graphKey != _stabilizerGraph) {
      _stabilizerGraph = graphKey;
      _stabilizer = graph == null
          ? null
          : CheckpointStabilizer(
              checkpointBeaconIds: graph.checkpointByBeaconId.keys,
              config: widget.stabilizerConfig,
            );
    }
    final url = _nav.map?.attraction.floorPlanUrl;
    if (url != null && url != _resolvedUrl && widget.debugPlanAspectRatio == null) {
      _resolveImage(url);
    }
    switch (_nav.status) {
      case NavigationStatus.routeAvailable:
        _showPicker = false;
        _pickOnPlan = false;
      case NavigationStatus.sitePassRequired when !_offeredTicket:
        _offeredTicket = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _offerTicket());
      case NavigationStatus.authRequired when !_askedLogin:
        _askedLogin = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _relogin());
      default:
        break;
    }
  }

  void _resolveImage(String url) {
    if (_listener != null) _stream?.removeListener(_listener!);
    _resolvedUrl = url;
    _aspectRatio = null;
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

  void _onSightings(BeaconSightingBatch batch) {
    final stabilizer = _stabilizer;
    if (stabilizer == null || !mounted) return;
    if (stabilizer.observe(batch.at, batch.rssiByBeaconId)) setState(() {});
  }

  Future<void> _offerTicket() async {
    if (!mounted) return;
    final buy = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => TicketRequiredSheet(
        title: sheetContext.l10n.indoorNavLockTitle,
        message: sheetContext.l10n.indoorNavLockMessage,
      ),
    );
    if (buy != true || !mounted) return;
    final areaId = _nav.tourismAreaId;
    TourismArea? area;
    for (final a in ArtifactRepository.instance.tourismAreas) {
      if (a.id == areaId) area = a;
    }
    if (area != null) {
      await openTicketPurchase(context, area);
    } else {
      await openTicketsForLockedBeacon(context);
    }
    if (!mounted) return;
    _offeredTicket = false;
    await _nav.retry();
  }

  Future<void> _relogin() async {
    if (!mounted) return;
    final navigator = Navigator.of(context);
    final ok = AuthController.instance.isLoggedIn
        ? await navigator.push<bool>(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              ) ??
              false
        : await AuthController.ensureLoggedIn(context);
    if (!ok || !mounted) return;
    await _nav.retry();
  }

  Future<void> _startScan() async {
    final error = await _scanner.startScan();
    if (mounted) setState(() => _scanError = error);
  }

  void _onPlanTap(Offset local, Size box) {
    final graph = _nav.graph;
    if (!_pickOnPlan || graph == null) return;
    final id = nearestNodeId(graph.nodes, local, box);
    if (id == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.l10n.indoorNavPickTooFar)));
      return;
    }
    _nav.requestRoute(NavigationStart.node(id));
  }

  String _beaconName(String beaconId) {
    for (final b in _nav.map?.beacons ?? const <MapBeacon>[]) {
      if (b.id.toLowerCase() == beaconId.toLowerCase() && b.name.isNotEmpty) {
        return b.name;
      }
    }
    return context.l10n.indoorNavCheckpointFallback;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.indoorNavTitle(widget.artifact.name))),
      body: ListenableBuilder(
        listenable: _nav,
        builder: (context, _) => Column(
          children: [
            ArtifactLocationLine(
              attractionId: widget.attractionId,
              tourismAreaId: widget.tourismAreaId,
              fallbackZone: widget.artifact.zone,
            ),
            Expanded(child: _planArea(context)),
            _panel(context),
          ],
        ),
      ),
    );
  }

  /// Sơ đồ hiện khi đồ thị còn dùng được (kể cả sau lỗi khi tính tuyến).
  bool get _showsPlan =>
      _nav.canPickStart || _nav.status == NavigationStatus.routeLoading;

  Widget _planArea(BuildContext context) {
    final l10n = context.l10n;
    if (_nav.status == NavigationStatus.loading ||
        _nav.status == NavigationStatus.idle) {
      return _Message(text: l10n.indoorNavLoading, busy: true);
    }
    if (!_showsPlan) return const SizedBox.shrink();
    final map = _nav.map, graph = _nav.graph;
    final url = map?.attraction.floorPlanUrl;
    if (map == null || graph == null || url == null) {
      return _Message(text: l10n.mapAttractionNoPlan);
    }
    final ratio = _aspectRatio;
    if (ratio == null) return const Center(child: CircularProgressIndicator());
    if (ratio <= 0) {
      return _Message(
        text: l10n.mapPlanLoadFailed,
        onRetry: () => setState(() => _resolveImage(url)),
      );
    }
    final route = _nav.canDrawRoute ? _nav.route : null;
    return NavigationPlanView(
      imageUrl: url,
      aspectRatio: ratio,
      graph: graph,
      route: route,
      artifactMarker: _artifactMarker(map),
      showGraph: _pickOnPlan,
      onTap: _pickOnPlan ? _onPlanTap : null,
    );
  }

  FloorPlanMarker? _artifactMarker(AttractionMap map) {
    for (final m in map.markers) {
      if (m.artifact != null &&
          m.id.toLowerCase() == widget.artifact.id.toLowerCase()) {
        return m;
      }
    }
    return null;
  }

  Widget _panel(BuildContext context) {
    final l10n = context.l10n;
    final status = _nav.status;
    final children = <Widget>[];

    void message(String text, {String? action, VoidCallback? onAction}) {
      children.add(Text(
        text,
        key: const ValueKey('indoor-nav-message'),
        style: const TextStyle(color: AppColors.textSecondary, height: 1.35),
      ));
      if (action != null) {
        children.add(const SizedBox(height: 8));
        children.add(Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(onPressed: onAction, child: Text(action)),
        ));
      }
    }

    switch (status) {
      case NavigationStatus.idle || NavigationStatus.loading:
        break;
      case NavigationStatus.graphUnavailable:
        message(l10n.indoorNavUnavailable,
            action: l10n.retry, onAction: _nav.retry);
      case NavigationStatus.destinationUnavailable:
        message(l10n.indoorNavDestinationUnavailable);
      case NavigationStatus.sitePassRequired:
        message(l10n.indoorNavSitePassRequired,
            action: l10n.ticketRequiredBuy, onAction: _offerTicket);
      case NavigationStatus.authRequired:
        message(l10n.indoorNavAuthRequired,
            action: l10n.login, onAction: _relogin);
      case NavigationStatus.networkError:
        message(l10n.indoorNavNetworkError,
            action: l10n.retry, onAction: _nav.retry);
      case NavigationStatus.planMismatch:
        message(l10n.indoorNavPlanMismatch,
            action: l10n.indoorNavReload, onAction: _nav.load);
      case NavigationStatus.noRoute:
        message(l10n.indoorNavNoRoute);
      case NavigationStatus.invalidCheckpoint:
        message(l10n.indoorNavInvalidStart);
      case NavigationStatus.routeLoading:
        children.add(const LinearProgressIndicator());
      case NavigationStatus.graphAvailable:
        break;
      case NavigationStatus.routeAvailable:
        final route = _nav.route!;
        children.add(Text(
          l10n.indoorNavRouteSummary(
            route.nodes.length,
            route.checkpoints.length,
          ),
          key: const ValueKey('indoor-nav-summary'),
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ));
        children.add(const SizedBox(height: 2));
        children.add(Text(
          l10n.indoorNavRouteNote,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ));
        if (!_showPicker) {
          children.add(Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _showPicker = true),
              icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
              label: Text(l10n.indoorNavChangeStart),
            ),
          ));
        }
    }

    if (_nav.canPickStart) {
      final suggestion = _suggestion(context);
      if (suggestion != null) {
        if (children.isNotEmpty) children.add(const SizedBox(height: 8));
        children.add(suggestion);
      }
      if (_showPicker || status != NavigationStatus.routeAvailable) {
        if (children.isNotEmpty) children.add(const SizedBox(height: 10));
        children.add(_startPicker(context));
      }
    }

    if (children.isEmpty) return const SizedBox.shrink();
    return Material(
      color: Colors.white,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.45,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: children,
            ),
          ),
        ),
      ),
    );
  }

  /// Gợi ý mốc beacon đã ổn định — luôn chờ khách bấm xác nhận, không tự
  /// tính lại tuyến.
  Widget? _suggestion(BuildContext context) {
    final graph = _nav.graph;
    final id = _stabilizer?.confirmed;
    if (graph == null || id == null || id == _dismissedCheckpoint) return null;
    if (graph.checkpointOf(id) == null) return null;
    final start = _nav.start;
    if (_nav.route != null &&
        start?.type == NavigationStartType.beacon &&
        start!.id.toLowerCase() == id) {
      return null;
    }
    final l10n = context.l10n;
    final hasRoute = _nav.status == NavigationStatus.routeAvailable;
    return Container(
      key: const ValueKey('indoor-nav-beacon-suggestion'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bluetooth_searching, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.indoorNavBeaconDetected(_beaconName(id)),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ElevatedButton(
                onPressed: () => _nav.requestRoute(NavigationStart.beacon(id)),
                child: Text(
                  hasRoute ? l10n.indoorNavRecalculate : l10n.indoorNavUseAsStart,
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _dismissedCheckpoint = id),
                child: Text(l10n.indoorNavDismiss),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _startPicker(BuildContext context) {
    final l10n = context.l10n;
    final graph = _nav.graph!;
    final scanner = _scanner;
    final scanError = _scanError ?? scanner.startError;
    final hasCheckpoints = graph.checkpointByBeaconId.isNotEmpty;
    return Column(
      key: const ValueKey('indoor-nav-start-picker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.indoorNavChooseStart,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        if (graph.entryNodeIds.isEmpty)
          Text(l10n.indoorNavNoEntrances,
              style: const TextStyle(color: AppColors.textSecondary)),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final (i, id) in graph.entryNodeIds.indexed)
              ActionChip(
                key: ValueKey('indoor-nav-entrance-$id'),
                avatar: const Icon(Icons.door_front_door_outlined, size: 18),
                label: Text(l10n.indoorNavEntrance(i + 1)),
                onPressed: _nav.isBusy
                    ? null
                    : () => _nav.requestRoute(NavigationStart.entrance(id)),
              ),
            FilterChip(
              key: const ValueKey('indoor-nav-pick-on-plan'),
              avatar: const Icon(Icons.touch_app_outlined, size: 18),
              label: Text(l10n.indoorNavPickOnPlan),
              selected: _pickOnPlan,
              onSelected: (v) => setState(() => _pickOnPlan = v),
            ),
          ],
        ),
        if (_pickOnPlan)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(l10n.indoorNavPickHint,
                style: const TextStyle(
                    fontSize: 12.5, color: AppColors.textSecondary)),
          ),
        if (hasCheckpoints) ...[
          const SizedBox(height: 6),
          if (!scanner.isScanning)
            Row(
              children: [
                const Icon(Icons.bluetooth_disabled,
                    size: 18, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    scanError ?? l10n.indoorNavBeaconOff,
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ),
                TextButton(
                  onPressed: _startScan,
                  child: Text(l10n.indoorNavStartScan),
                ),
              ],
            )
          else if (_stabilizer?.confirmed == null)
            Text(l10n.indoorNavBeaconWaiting,
                style: const TextStyle(
                    fontSize: 12.5, color: AppColors.textSecondary)),
        ],
      ],
    );
  }
}

/// Sơ đồ + tuyến. Cùng một khung AspectRatio cho ảnh, CustomPaint và ghim,
/// cùng phép đổi `x * width, y * height` ([planToBox]).
class NavigationPlanView extends StatelessWidget {
  const NavigationPlanView({
    super.key,
    required this.imageUrl,
    required this.aspectRatio,
    required this.graph,
    this.route,
    this.artifactMarker,
    this.showGraph = false,
    this.onTap,
  });

  final String imageUrl;
  final double aspectRatio;
  final NavigationGraph graph;

  /// Chỉ truyền tuyến đã qua kiểm tra planKey ([NavigationController.canDrawRoute]).
  final NavigationRoute? route;
  final FloorPlanMarker? artifactMarker;
  final bool showGraph;
  final void Function(Offset local, Size box)? onTap;

  static const double _markerSize = 30;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final route = this.route;
    final edges = showGraph
        ? [
            for (final e in graph.edges)
              if ((graph.node(e.fromNodeId), graph.node(e.toNodeId))
                  case (final NavNode a, final NavNode b))
                (a, b),
          ]
        : const <(NavNode, NavNode)>[];
    final checkpointNodes = route == null
        ? const <NavNode>[]
        : [
            for (final c in route.checkpoints)
              for (final n in route.nodes)
                if (n.id == c.nodeId) n,
          ];
    final entrances = route == null
        ? [for (final id in graph.entryNodeIds) ?graph.node(id)]
        : const <NavNode>[];

    return InteractiveViewer(
      maxScale: 5,
      child: Center(
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: LayoutBuilder(
            builder: (context, box) {
              final size = Size(box.maxWidth, box.maxHeight);
              Widget marker(
                String key,
                double x,
                double y,
                Widget child, {
                String? tooltip,
              }) {
                final p = planToBox(x, y, size);
                return Positioned(
                  key: ValueKey(key),
                  left: p.dx - _markerSize / 2,
                  top: p.dy - _markerSize / 2,
                  width: _markerSize,
                  height: _markerSize,
                  child: tooltip == null
                      ? child
                      : Tooltip(message: tooltip, child: child),
                );
              }

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: onTap == null
                    ? null
                    : (d) => onTap!(d.localPosition, size),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Image.network(
                        imageUrl,
                        fit: BoxFit.fill,
                        errorBuilder: (_, _, _) =>
                            const ColoredBox(color: AppColors.surfaceTint),
                      ),
                    ),
                    Positioned.fill(
                      child: CustomPaint(
                        key: const ValueKey('indoor-nav-route-paint'),
                        painter: NavigationRoutePainter(
                          route: route?.nodes ?? const [],
                          graphEdges: edges,
                        ),
                      ),
                    ),
                    if (showGraph)
                      for (final n in graph.nodes)
                        Positioned(
                          left: planToBox(n.x, n.y, size).dx - 4,
                          top: planToBox(n.x, n.y, size).dy - 4,
                          width: 8,
                          height: 8,
                          child: const IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                    for (final n in entrances)
                      marker(
                        'indoor-nav-entrance-marker-${n.id}',
                        n.x,
                        n.y,
                        const _Dot(
                          color: Colors.white,
                          border: AppColors.success,
                          icon: Icons.door_front_door_outlined,
                        ),
                      ),
                    for (final n in checkpointNodes)
                      marker(
                        'indoor-nav-checkpoint-${n.id}',
                        n.x,
                        n.y,
                        const _Dot(
                          color: Colors.white,
                          border: Color(0xFF1E88E5),
                          icon: Icons.bluetooth,
                        ),
                      ),
                    if (artifactMarker case final m?)
                      marker(
                        'indoor-nav-artifact',
                        m.x,
                        m.y,
                        const _Dot(
                          color: AppColors.primary,
                          border: Colors.white,
                          icon: Icons.museum_outlined,
                        ),
                        tooltip: m.name,
                      ),
                    if (route != null) ...[
                      marker(
                        'indoor-nav-destination',
                        route.nodes.last.x,
                        route.nodes.last.y,
                        const _Dot(
                          color: AppColors.accent,
                          border: Colors.white,
                          icon: Icons.flag,
                        ),
                        tooltip: l10n.indoorNavDestinationLabel,
                      ),
                      marker(
                        'indoor-nav-start',
                        route.nodes.first.x,
                        route.nodes.first.y,
                        const _Dot(
                          color: AppColors.success,
                          border: Colors.white,
                          icon: Icons.my_location,
                        ),
                        tooltip: l10n.indoorNavStartLabel,
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.border, required this.icon});

  final Color color;
  final Color border;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Icon(
        icon,
        size: 16,
        color: color == Colors.white ? border : Colors.white,
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.onRetry, this.busy = false});

  final String text;
  final VoidCallback? onRetry;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (busy) ...[
              const CircularProgressIndicator(),
              const SizedBox(height: 12),
            ],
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
