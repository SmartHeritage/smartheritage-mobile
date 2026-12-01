import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/attraction.dart';
import '../../data/ticket_repository.dart';
import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';

/// "50.000 ₫" — backend chỉ bán bằng đồng, số nguyên.
String formatVnd(int amount) =>
    '${NumberFormat.decimalPattern('vi').format(amount)} ₫';

String formatTicketDate(DateTime date) =>
    DateFormat('dd/MM/yyyy HH:mm').format(date);

/// Ảnh bìa địa điểm (không có ảnh thì ô màu có icon) cạnh tên + địa chỉ.
class TicketAreaImage extends StatelessWidget {
  const TicketAreaImage({super.key, required this.area, this.size = 56});

  final TourismArea area;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppColors.surfaceTint,
      child: Center(
        child: Icon(
          Icons.account_balance_outlined,
          color: AppColors.primary,
          size: size * 0.45,
        ),
      ),
    );
    final url = area.imageUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox.square(
        dimension: size,
        child: url == null
            ? placeholder
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}

class TicketAreaHeader extends StatelessWidget {
  const TicketAreaHeader({super.key, required this.area});

  final TourismArea area;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        TicketAreaImage(area: area, size: 64),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                area.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              if (area.address case final address?) ...[
                const SizedBox(height: 4),
                Text(
                  address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Gói đang bán: tên, mô tả admin viết, giá.
class TicketPackageCard extends StatelessWidget {
  const TicketPackageCard({super.key, required this.package});

  final SitePackage package;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.confirmation_number_outlined,
                color: AppColors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  package.name,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                formatVnd(package.amount),
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          if (package.description case final description?) ...[
            const SizedBox(height: 10),
            Text(
              description,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Vé đang có. Backend không ràng vé với ngày tham quan, hầu hết vé không
/// hết hạn (`expiresAt` null) — ghi rõ để khách khỏi hỏi.
class TicketPassCard extends StatelessWidget {
  const TicketPassCard({super.key, required this.pass, this.package});

  final SitePass pass;
  final SitePackage? package;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final activated = pass.activatedAt;
    final expires = pass.expiresAt;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_outlined, color: AppColors.success),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.ticketOwnedTitle,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.success,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.ticketOwnedBody,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          if (activated != null)
            _line(l10n.ticketActivatedAt(formatTicketDate(activated))),
          _line(
            expires == null
                ? l10n.ticketNoExpiry
                : l10n.ticketExpiresAt(formatTicketDate(expires)),
          ),
        ],
      ),
    );
  }

  Widget _line(String text) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Text(
      text,
      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
    ),
  );
}

/// Một dòng thông báo có icon (địa điểm miễn phí, lỗi tải, đơn bị kẹt…).
class TicketNotice extends StatelessWidget {
  const TicketNotice({
    super.key,
    required this.icon,
    required this.message,
    this.color = AppColors.textSecondary,
  });

  final IconData icon;
  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
