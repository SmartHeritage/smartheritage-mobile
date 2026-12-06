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

/// Trạng thái vé của một địa điểm trên danh sách.
class _AreaTicket {
  const _AreaTicket(this.area, this.package, this.pass);

  final TourismArea area;
  final SitePackage? package;
  final SitePass? pass;
}

/// "Vé tham quan": mọi địa điểm, cái nào bán vé thì ghi giá hoặc "Đã có vé",
/// cái nào không bán thì "Miễn phí". Bấm một địa điểm → [TicketPurchaseScreen].
///
/// Backend không có route liệt kê gói của mọi địa điểm — hỏi
/// `GET /payments/packages` từng địa điểm (số địa điểm ít).
class TicketsScreen extends StatefulWidget {
  const TicketsScreen({super.key});

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> {
  List<_AreaTicket>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = TicketRepository.instance;
    final areas = ArtifactRepository.instance.tourismAreas;
    setState(() => _error = null);
    try {
      final results = await Future.wait([
        repo.passes(),
        Future.wait([for (final area in areas) repo.packageFor(area.id)]),
      ]);
      if (!mounted) return;
      final now = DateTime.now();
      final passes = (results[0] as List<SitePass>).where(
        (p) => p.isActiveAt(now),
      );
      final packages = results[1] as List<SitePackage?>;
      final items = [
        for (var i = 0; i < areas.length; i++)
          _AreaTicket(
            areas[i],
            packages[i],
            passes.where((p) => p.tourismAreaId == areas[i].id).firstOrNull,
          ),
      ];
      // Địa điểm bán vé lên trước, miễn phí xuống cuối.
      items.sort((a, b) {
        final rank = (a.package == null ? 1 : 0) - (b.package == null ? 1 : 0);
        return rank != 0 ? rank : a.area.name.compareTo(b.area.name);
      });
      setState(() => _items = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _open(TourismArea area) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => TicketPurchaseScreen(area: area)));
    // Có thể vừa mua xong — làm mới trạng thái.
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.ticketTitle)),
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
            if (_error case final error? when items == null) ...[
              TicketNotice(icon: Icons.cloud_off_outlined, message: error),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: Text(l10n.retry)),
            ] else if (items == null)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (items.isEmpty)
              TicketNotice(
                icon: Icons.info_outline,
                message: l10n.ticketNoAreas,
              )
            else
              for (final item in items)
                _AreaRow(item: item, onTap: () => _open(item.area)),
          ],
        ),
      ),
    );
  }
}

class _AreaRow extends StatelessWidget {
  const _AreaRow({required this.item, required this.onTap});

  final _AreaTicket item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (label, color) = switch (item) {
      _AreaTicket(pass: _?) => (l10n.ticketOwnedShort, AppColors.success),
      _AreaTicket(package: final package?) => (
        formatVnd(package.amount),
        AppColors.primary,
      ),
      _ => (l10n.ticketFreeShort, AppColors.textSecondary),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            children: [
              TicketAreaImage(area: item.area),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.area.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (item.package case final package?
                        when item.pass == null) ...[
                      const SizedBox(height: 2),
                      Text(
                        package.name,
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
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: color,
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

/// Mở "Vé tham quan" — phải đăng nhập (vé gắn với tài khoản).
Future<void> openTickets(BuildContext context) async {
  final navigator = Navigator.of(context);
  if (!await AuthController.ensureLoggedIn(context)) return;
  navigator.push(MaterialPageRoute(builder: (_) => const TicketsScreen()));
}

/// Từ sheet "cần mua vé" khi quét beacon/QR. Biết hiện vật [artifactId] (QR,
/// hay beacon đã resolve ra hiện vật mà backend từ chối lượt ghé) và danh mục
/// biết nó thuộc địa điểm nào → mở thẳng màn mua của địa điểm đó. Không thì
/// đoán, vì backend không cho biết beacon bị khoá thuộc địa điểm nào (bộ
/// UUID/major/minor không công khai): đúng một địa điểm đang bán vé mà khách
/// chưa có vé → mở thẳng màn mua của nó; không thì mở danh sách để khách tự
/// chọn.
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
    final now = DateTime.now();
    final results = await Future.wait([
      repo.passes(),
      Future.wait([for (final area in areas) repo.packageFor(area.id)]),
    ]);
    final owned = {
      for (final p in results[0] as List<SitePass>)
        if (p.isActiveAt(now)) p.tourismAreaId,
    };
    final packages = results[1] as List<SitePackage?>;
    final unpaid = [
      for (var i = 0; i < areas.length; i++)
        if (packages[i] != null && !owned.contains(areas[i].id)) areas[i],
    ];
    if (unpaid.length == 1) only = unpaid.single;
  } on ApiException {
    // Không đoán được thì để khách chọn trong danh sách.
  }
  if (!context.mounted) return;
  if (only != null) {
    await openTicketPurchase(context, only);
  } else {
    await openTickets(context);
  }
}

/// Mở màn mua vé của một địa điểm — phải đăng nhập. Xong khi khách rời màn
/// mua vé, để bên gọi làm mới trạng thái vé.
Future<void> openTicketPurchase(BuildContext context, TourismArea area) async {
  final navigator = Navigator.of(context);
  if (!await AuthController.ensureLoggedIn(context)) return;
  await navigator.push(
    MaterialPageRoute(builder: (_) => TicketPurchaseScreen(area: area)),
  );
}
