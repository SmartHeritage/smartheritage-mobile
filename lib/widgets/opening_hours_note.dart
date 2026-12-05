import 'package:flutter/material.dart';

import '../data/opening_hours_repository.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

/// Ghi chú dưới gói đầy đủ: giờ mở cửa của địa điểm và gói có hiệu lực tới
/// giờ đóng cửa (Project Owner 05/12/2026). Địa điểm chưa đặt giờ hoặc lỗi
/// mạng thì không hiện gì — việc mua gói vẫn như cũ.
class OpeningHoursNote extends StatefulWidget {
  const OpeningHoursNote({super.key, required this.tourismAreaId, this.load});

  final String tourismAreaId;

  /// Nguồn dữ liệu (test); mặc định [OpeningHoursRepository.instance].
  final Future<OpeningHours?> Function(String tourismAreaId)? load;

  @override
  State<OpeningHoursNote> createState() => _OpeningHoursNoteState();
}

class _OpeningHoursNoteState extends State<OpeningHoursNote> {
  late final Future<OpeningHours?> _hours = (widget.load ??
          OpeningHoursRepository.instance.fetch)(widget.tourismAreaId)
      .catchError((Object _) => null);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<OpeningHours?>(
      future: _hours,
      builder: (context, snapshot) {
        final hours = snapshot.data;
        if (hours == null) return const SizedBox.shrink();
        final l10n = context.l10n;
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            key: const ValueKey('opening-hours-note'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.schedule, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${l10n.openingHoursLine(hours.timeRange, hours.days(l10n.openingHoursEveryDay))}\n'
                  '${l10n.openingHoursPassRule}',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.textSecondary,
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
