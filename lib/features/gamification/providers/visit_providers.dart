import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../repositories/gamification_repository.dart';

/// `true` nếu user hiện tại đã check-in "Đã đến" tại Observation có id
/// được truyền vào. Realtime: nút "Đã đến" tự chuyển sang trạng thái đã
/// hoàn thành ngay khi check-in thành công.
final isVisitedProvider =
    StreamProvider.family.autoDispose<bool, String>((ref, observationId) {
  final currentUser = ref.watch(currentUserProvider).valueOrNull;
  if (currentUser == null) return Stream.value(false);

  final repo = ref.watch(gamificationRepositoryProvider);
  return repo.watchIsVisited(currentUser.id, observationId);
});
