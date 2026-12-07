import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../models/saved_place_model.dart';

/// Ghim đã lưu: giọt nước màu theo loại, bên trong là icon loại đó.
/// Đặt Marker với `alignment: Alignment.topCenter` để mũi ghim chạm đúng
/// tọa độ.
class SavedPlacePin extends StatelessWidget {
  final String type;

  const SavedPlacePin({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    final color = SavedPlaceType.color(type);

    return Stack(
      alignment: const Alignment(0, -0.3),
      children: [
        Icon(
          Icons.location_on_rounded,
          size: 46,
          color: color,
          shadows: [
            Shadow(color: Colors.black.withOpacity(0.35), blurRadius: 6),
          ],
        ),
        Container(
          width: 20,
          height: 20,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Icon(SavedPlaceType.icon(type), size: 12, color: color),
        ),
      ],
    );
  }
}

/// Ghim ĐỎ tạm thời xuất hiện khi nhấn giữ bản đồ (chưa lưu). Có hiệu ứng
/// "rơi xuống" nhẹ cho dễ nhận ra.
class DraftPin extends StatelessWidget {
  const DraftPin({super.key});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, -22 * (1 - value)),
          child: Opacity(opacity: value.clamp(0.0, 1.0), child: child),
        );
      },
      child: Icon(
        Icons.location_on_rounded,
        size: 48,
        color: AppColors.error,
        shadows: [
          Shadow(color: Colors.black.withOpacity(0.4), blurRadius: 6),
        ],
      ),
    );
  }
}
