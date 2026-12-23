import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/services/user_firestore_service.dart';
import '../providers/community_providers.dart';

/// Chỉ số tab của sheet danh sách theo dõi.
class FollowListTab {
  static const followers = 0; // Người theo dõi
  static const following = 1; // Đang theo dõi
}

/// Mở bottom sheet liệt kê "Người theo dõi" / "Đang theo dõi" của
/// [userId]. [initialTab] chọn tab mở sẵn (xem [FollowListTab]).
Future<void> showFollowListSheet(
  BuildContext context, {
  required String userId,
  int initialTab = FollowListTab.followers,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.75,
      child: _FollowListSheet(userId: userId, initialTab: initialTab),
    ),
  );
}

class _FollowListSheet extends ConsumerWidget {
  final String userId;
  final int initialTab;

  const _FollowListSheet({required this.userId, required this.initialTab});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final followerCount =
        ref.watch(followerIdsProvider(userId)).valueOrNull?.length;
    final followingCount =
        ref.watch(followingIdsProvider(userId)).valueOrNull?.length;

    String label(String text, int? count) =>
        count == null ? text : '$text ($count)';

    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: label('Người theo dõi', followerCount)),
              Tab(text: label('Đang theo dõi', followingCount)),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _UserIdList(
                  idsAsync: ref.watch(followerIdsProvider(userId)),
                  emptyText: 'Chưa có ai theo dõi.',
                ),
                _UserIdList(
                  idsAsync: ref.watch(followingIdsProvider(userId)),
                  emptyText: 'Chưa theo dõi ai.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UserIdList extends StatelessWidget {
  final AsyncValue<List<String>> idsAsync;
  final String emptyText;

  const _UserIdList({required this.idsAsync, required this.emptyText});

  @override
  Widget build(BuildContext context) {
    return idsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Lỗi: $e')),
      data: (ids) {
        if (ids.isEmpty) {
          return Center(
            child: Text(emptyText, style: Theme.of(context).textTheme.bodySmall),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 16),
          itemCount: ids.length,
          itemBuilder: (_, i) => _UserTile(userId: ids[i]),
        );
      },
    );
  }
}

class _UserTile extends ConsumerWidget {
  final String userId;

  const _UserTile({required this.userId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(userProfileProvider(userId)).valueOrNull;

    // Đang tải hoặc tài khoản đã bị xóa.
    if (profile == null) {
      return const ListTile(
        leading: CircleAvatar(child: Icon(Icons.person_outline)),
        title: Text('Người dùng không còn tồn tại'),
      );
    }

    final name =
        profile.displayName.isNotEmpty ? profile.displayName : profile.username;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: AppColors.primary.withOpacity(0.15),
        backgroundImage:
            profile.avatarUrl != null ? NetworkImage(profile.avatarUrl!) : null,
        child: profile.avatarUrl == null
            ? Text(
                profile.username.isNotEmpty
                    ? profile.username[0].toUpperCase()
                    : '?',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryTextOf(theme.brightness),
                ),
              )
            : null,
      ),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('@${profile.username} · Level ${profile.level}'),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () {
        // Lấy router trước khi đóng sheet (sau pop, context của sheet
        // không còn dùng được).
        final router = GoRouter.of(context);
        Navigator.of(context).pop();
        router.push('/profile/$userId');
      },
    );
  }
}
