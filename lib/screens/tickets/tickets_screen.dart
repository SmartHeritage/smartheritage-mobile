import 'package:flutter/material.dart';

import '../../data/artifact_repository.dart';
import '../../data/attraction.dart';
import '../../data/ticket_repository.dart';
import '../../l10n/l10n.dart';
import '../../services/api_client.dart';
import '../../state/auth_state.dart';
import '../../theme/app_theme.dart';
import 'ticket_purchase_screen.dart';
import 'ticket_widgets.dart';

/// Màn "Vé của tôi" (mục 3 task FE-VE-01):
/// - Nhóm **Sắp tới / đang dùng**: `NOT_ACTIVATED`, `ACTIVATED`;
/// - Nhóm **Lịch sử**: `USED`, `EXPIRED`, `REFUNDED`.
/// - Vé `ACTIVATED` hiện "Hiệu lực đến 17:00 hôm nay".
/// - Vé `NOT_ACTIVATED` có ngày đi là hôm nay và đang trong giờ mở cửa: hiện
///   nút **Kích hoạt** (`method: MANUAL_APP`).
/// - Nút **Mua vé** mở danh sách địa điểm để khách chọn mua vé mới.
class TicketsScreen extends StatefulWidget {
  const TicketsScreen({super.key});

  /// Đồng hồ giả cho widget test để kiểm tra điều kiện hiện nút Kích hoạt.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> {
  List<SitePass>? _passes;
  final Map<String, int> _warningMinutesByArea = {};
  /// Vé đang gửi lệnh kích hoạt (sau khi khách đã xác nhận) — nút hiện vòng xoay.
  String? _activatingPassId;

  /// Đang mở hộp thoại hoặc đang gửi — chặn bấm hai lần, không hiện vòng xoay
  /// khi hộp thoại còn mở (vòng xoay sau lớp phủ vừa thừa vừa không bao giờ dừng).
  bool _activationBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = TicketRepository.instance;
    setState(() => _error = null);
    try {
      final passes = await repo.passes();
      final now = TicketsScreen.clock();
      final todayAreas = {
        for (final p in passes)
          if (p.isUnactivatedForToday(now)) p.tourismAreaId,
      };
      for (final areaId in todayAreas) {
        if (_warningMinutesByArea.containsKey(areaId)) continue;
        try {
          final schedule = await repo.getVisitDates(areaId);
          _warningMinutesByArea[areaId] = schedule.closingWarningMinutes;
        } on Exception {
          _warningMinutesByArea[areaId] = 30;
        }
      }
      if (!mounted) return;
      setState(() => _passes = passes);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _activate(SitePass pass) async {
    if (_activationBusy) return;
    _activationBusy = true;
    try {
      final activated = await promptAndActivateTicket(
        context,
        pass: pass,
        method: ActivationMethod.manualApp,
        closingWarningMinutes: _warningMinutesByArea[pass.tourismAreaId] ?? 30,
        now: TicketsScreen.clock(),
        onConfirmed: () {
          if (mounted) setState(() => _activatingPassId = pass.id);
        },
      );
      if (activated != null && mounted) {
        await _load();
      }
    } finally {
      _activationBusy = false;
      if (mounted) setState(() => _activatingPassId = null);
    }
  }

  Future<void> _openBuyPicker() async {
    final areas = ArtifactRepository.instance.tourismAreas;
    if (areas.isEmpty) {
      try {
        await ArtifactRepository.instance.ensureLoaded();
      } on Exception {
        // Bỏ qua — danh sách địa điểm bên dưới sẽ báo rỗng nếu vẫn chưa tải được.
      }
    }
    if (!mounted) return;
    final availableAreas = ArtifactRepository.instance.tourismAreas;
    if (availableAreas.length == 1) {
      await _openPurchase(availableAreas.single);
      return;
    }
    final picked = await showModalBottomSheet<TourismArea>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _BuySitePickerSheet(areas: availableAreas),
    );
    if (picked != null && mounted) {
      await _openPurchase(picked);
    }
  }

  Future<void> _openPurchase(TourismArea area) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => TicketPurchaseScreen(area: area)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final passes = _passes;
    final now = TicketsScreen.clock();
    final upcoming = passes == null
        ? const <SitePass>[]
        : [for (final p in passes) if (p.status.isUpcomingOrActive) p];
    final history = passes == null
        ? const <SitePass>[]
        : [for (final p in passes) if (p.status.isHistory) p];

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.myTicketsTitle),
        actions: [
          TextButton.icon(
            key: const ValueKey('buy-new-ticket-button'),
            onPressed: _openBuyPicker,
            icon: const Icon(Icons.add, size: 18),
            label: Text(l10n.myTicketsBuyNew),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            if (_error case final error?) ...[
              TicketNotice(icon: Icons.cloud_off_outlined, message: error),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: Text(l10n.retry)),
              const SizedBox(height: 16),
            ],
            if (passes == null && _error == null)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (passes != null && passes.isEmpty && _error == null) ...[
              TicketNotice(
                icon: Icons.confirmation_number_outlined,
                message: l10n.myTicketsEmpty,
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                key: const ValueKey('empty-buy-ticket-button'),
                onPressed: _openBuyPicker,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.add_shopping_cart_outlined, size: 19),
                label: Text(l10n.myTicketsBuyNew),
              ),
            ] else if (passes != null) ...[
              _SectionTitle(
                key: const ValueKey('upcoming-tickets-section'),
                title: l10n.myTicketsUpcomingSection,
                count: upcoming.length,
              ),
              const SizedBox(height: 10),
              if (upcoming.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    l10n.myTicketsEmptyUpcoming,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              else
                for (final pass in upcoming)
                  MyTicketCard(
                    pass: pass,
                    now: now,
                    activating: _activatingPassId == pass.id,
                    onActivate: () => _activate(pass),
                  ),
              const SizedBox(height: 16),
              _SectionTitle(
                key: const ValueKey('history-tickets-section'),
                title: l10n.myTicketsHistorySection,
                count: history.length,
              ),
              const SizedBox(height: 10),
              if (history.isEmpty)
                Text(
                  l10n.myTicketsEmptyHistory,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                )
              else
                for (final pass in history)
                  MyTicketCard(pass: pass, now: now),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({super.key, required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.surfaceTint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Bảng chọn địa điểm để mua vé mới từ màn "Vé của tôi".
class _BuySitePickerSheet extends StatefulWidget {
  const _BuySitePickerSheet({required this.areas});

  final List<TourismArea> areas;

  @override
  State<_BuySitePickerSheet> createState() => _BuySitePickerSheetState();
}

class _BuySitePickerSheetState extends State<_BuySitePickerSheet> {
  Map<String, SitePackage?>? _packages;

  @override
  void initState() {
    super.initState();
    _loadOffers();
  }

  Future<void> _loadOffers() async {
    final repo = TicketRepository.instance;
    final map = <String, SitePackage?>{};
    await Future.wait([
      for (final area in widget.areas)
        () async {
          try {
            map[area.id] = await repo.packageFor(area.id);
          } on ApiException {
            map[area.id] = null;
          }
        }(),
    ]);
    if (mounted) setState(() => _packages = map);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final packages = _packages;
    final sorted = [...widget.areas];
    if (packages != null) {
      sorted.sort((a, b) {
        final rank =
            (packages[a.id] == null ? 1 : 0) - (packages[b.id] == null ? 1 : 0);
        return rank != 0 ? rank : a.name.compareTo(b.name);
      });
    }
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          children: [
            Text(
              l10n.myTicketsChooseSiteTitle,
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            if (sorted.isEmpty)
              TicketNotice(
                icon: Icons.info_outline,
                message: l10n.ticketNoAreas,
              )
            else
              for (final area in sorted)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).pop(area),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: Row(
                        children: [
                          TicketAreaImage(area: area),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              area.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (packages != null)
                            Text(
                              packages[area.id] != null
                                  ? formatVnd(packages[area.id]!.amount)
                                  : l10n.ticketFreeShort,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: packages[area.id] != null
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          const Icon(
                            Icons.chevron_right,
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// Mở "Vé của tôi" — phải đăng nhập (vé gắn với tài khoản).
Future<void> openTickets(BuildContext context) async {
  final navigator = Navigator.of(context);
  if (!await AuthController.ensureLoggedIn(context)) return;
  await navigator.push(
    MaterialPageRoute(builder: (_) => const TicketsScreen()),
  );
}

/// Từ sheet "cần mua vé" khi quét beacon/QR. Biết hiện vật [artifactId] và danh
/// mục biết nó thuộc địa điểm nào → mở thẳng màn mua của địa điểm đó. Không thì
/// nếu đúng một địa điểm đang bán vé mà khách chưa có vé đã kích hoạt → mở thẳng
/// màn mua của nó; không thì mở "Vé của tôi" để khách kích hoạt hoặc chọn mua.
Future<void> openTicketsForLockedBeacon(
  BuildContext context, {
  String? artifactId,
}) async {
  final known = artifactId == null
      ? null
      : ArtifactRepository.instance.areaOfArtifact(artifactId);
  if (known != null) return openTicketPurchase(context, known);
  final repo = TicketRepository.instance;
  final areas = ArtifactRepository.instance.tourismAreas;
  TourismArea? only;
  try {
    final now = TicketsScreen.clock();
    final results = await Future.wait([
      repo.passes(),
      Future.wait([for (final area in areas) repo.packageFor(area.id)]),
    ]);
    final passes = results[0] as List<SitePass>;
    // Nếu khách đã có vé `NOT_ACTIVATED` hôm nay thì mở thẳng "Vé của tôi" để
    // khách bấm Kích hoạt, không dẫn nhầm vào mua thêm vé trùng ngày.
    if (passes.any((p) => p.isUnactivatedForToday(now))) {
      if (!context.mounted) return;
      await openTickets(context);
      return;
    }
    final owned = {
      for (final p in passes)
        if (p.isActiveAt(now)) p.tourismAreaId,
    };
    final packages = results[1] as List<SitePackage?>;
    final unpaid = [
      for (var i = 0; i < areas.length; i++)
        if (packages[i] != null && !owned.contains(areas[i].id)) areas[i],
    ];
    if (unpaid.length == 1) only = unpaid.single;
  } on ApiException {
    // Không đoán được thì mở màn Vé của tôi.
  }
  if (!context.mounted) return;
  if (only != null) {
    await openTicketPurchase(context, only);
  } else {
    await openTickets(context);
  }
}

/// Mở màn mua vé của một địa điểm — phải đăng nhập.
Future<void> openTicketPurchase(BuildContext context, TourismArea area) async {
  final navigator = Navigator.of(context);
  if (!await AuthController.ensureLoggedIn(context)) return;
  await navigator.push(
    MaterialPageRoute(builder: (_) => TicketPurchaseScreen(area: area)),
  );
}
