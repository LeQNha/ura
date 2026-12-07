import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';

/// ⚠️ CÔNG CỤ PHỤ (DEV TOOL) — KHÔNG thuộc tính năng chính thức của app.
///
/// Dùng để thêm nhanh Observation mà không cần đi tới địa điểm thật.
///
/// Cách hoạt động: nút [DevQuickAddToggle] trên màn Bản đồ bật/tắt
/// [devQuickAddEnabledProvider]. Khi BẬT, nhấn giữ trên bản đồ sẽ mở form
/// tạo Observation tại đúng điểm đó (thay vì mở bảng ghim địa điểm như
/// bình thường). Khi TẮT (mặc định), bản đồ hoạt động y hệt như cũ.
///
/// ẨN KHI DEMO: chỉ cần comment 1 dòng `const DevQuickAddToggle(),` trong
/// map_page.dart (tìm chữ "[DEV-TOOL]"). Không có nút thì không ai bật
/// được chế độ này, nên các đoạn code còn lại tự động không có tác dụng.
final devQuickAddEnabledProvider = StateProvider<bool>((ref) => false);

class DevQuickAddToggle extends ConsumerWidget {
  const DevQuickAddToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(devQuickAddEnabledProvider);

    return Padding(
      // Tự mang khoảng cách bên dưới theo nút, để khi comment 1 dòng gọi
      // widget này đi thì các nút còn lại vẫn cách nhau đều.
      padding: const EdgeInsets.only(bottom: 12),
      child: FloatingActionButton(
        heroTag: 'dev_quick_add',
        mini: true,
        backgroundColor: enabled ? Colors.deepPurple : AppColors.surfaceLight,
        foregroundColor: enabled ? Colors.white : Colors.deepPurple,
        tooltip: enabled
            ? 'Thêm nhanh Observation: ĐANG BẬT (bấm để tắt)'
            : 'Thêm nhanh Observation (dev)',
        onPressed: () {
          final next = !enabled;
          ref.read(devQuickAddEnabledProvider.notifier).state = next;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  next
                      ? 'Chế độ thêm nhanh BẬT: nhấn giữ trên bản đồ để tạo '
                          'Observation tại điểm đó.'
                      : 'Chế độ thêm nhanh đã TẮT.',
                ),
                duration: const Duration(seconds: 3),
              ),
            );
        },
        child: const Icon(Icons.edit_location_alt),
      ),
    );
  }
}
