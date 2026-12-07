import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/navigation_providers.dart';
import '../../map/views/map_page.dart';
import '../../scanner/views/scanner_page.dart';
import 'home_feed_page.dart';

/// Shell chứa 3 tab chính: Bản đồ, Khám phá/Feed, Quét (AR Scanner).
///
/// Dùng IndexedStack để giữ state từng tab. Index tab lưu trong
/// `selectedTabIndexProvider` (core/).
///
/// ⚠️ `ScannerPage` có hằng số `_scannerTabIndex` PHẢI khớp vị trí của nó
/// trong `_tabs` (hiện là index 2) — nếu đổi thứ tự tab, cập nhật lại.
///
/// Thanh điều hướng dùng `NavigationBar` chuẩn của Material 3; màu sắc
/// (nền, chỉ báo amber, nhãn) đã được định nghĩa trong `AppTheme`.
class HomeShellPage extends ConsumerWidget {
  const HomeShellPage({super.key});

  static const _tabs = [
    MapPage(),
    HomeFeedPage(),
    ScannerPage(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedIndex = ref.watch(selectedTabIndexProvider);

    return Scaffold(
      body: IndexedStack(
        index: selectedIndex,
        children: _tabs,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) =>
            ref.read(selectedTabIndexProvider.notifier).state = index,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Bản đồ',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Khám phá',
          ),
          NavigationDestination(
            icon: Icon(Icons.center_focus_strong_outlined),
            selectedIcon: Icon(Icons.center_focus_strong),
            label: 'Quét',
          ),
        ],
      ),
    );
  }
}
