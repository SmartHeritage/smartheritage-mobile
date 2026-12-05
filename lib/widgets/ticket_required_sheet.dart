import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

/// Bottom sheet khi khách đứng cạnh beacon của địa điểm bán vé mà chưa có vé
/// (chỉ bản V2). Backend giấu hiện vật của beacon đó nên app không có gì để
/// giới thiệu — chỉ mời mua vé.
///
/// Đóng sheet trả `true` khi khách bấm "Mua vé", `null` khi "Để sau"/vuốt.
class TicketRequiredSheet extends StatelessWidget {
  const TicketRequiredSheet({super.key, this.title, this.message});

  /// Tiêu đề/lời nhắn riêng cho ngữ cảnh khác luồng quét (vd. màn Chỉ đường —
  /// Project Owner 05/12/2026). Bỏ trống thì dùng câu của luồng quét như cũ.
  final String? title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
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
          const SizedBox(height: 20),
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.surfaceTint,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.confirmation_number_outlined,
                size: 32,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title ?? l10n.ticketRequiredTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message ?? l10n.ticketRequiredMessage,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.confirmation_number_outlined, size: 20),
            label: Text(l10n.ticketRequiredBuy),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.beaconLater),
          ),
        ],
      ),
    );
  }
}
