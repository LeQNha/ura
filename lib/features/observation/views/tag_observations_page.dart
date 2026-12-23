import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/state_widgets.dart';
import '../models/observation_model.dart';
import '../repositories/observation_repository.dart';
import '../widgets/observation_card.dart';

final _observationsByTagProvider = StreamProvider.family
    .autoDispose<List<ObservationModel>, String>((ref, tag) {
  return ref.watch(observationRepositoryProvider).watchObservationsByTag(tag);
});

/// Danh sách các Observation có cùng một tag — mở khi bấm vào một tag
/// ở trang chi tiết Observation.
class TagObservationsPage extends ConsumerWidget {
  /// Tag đã chuẩn hóa (không có dấu `#`).
  final String tag;

  const TagObservationsPage({super.key, required this.tag});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final observationsAsync = ref.watch(_observationsByTagProvider(tag));

    return Scaffold(
      appBar: AppBar(title: Text('#$tag')),
      body: observationsAsync.when(
        data: (observations) {
          if (observations.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.sell_outlined,
              title: 'Chưa có Observation nào',
              subtitle: 'Không có Observation nào được gắn tag #$tag.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            // +1 cho dòng tiêu đề đếm số lượng ở đầu danh sách.
            itemCount: observations.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Text(
                  '${observations.length} Observation có tag #$tag',
                  style: theme.textTheme.titleSmall,
                );
              }
              final observation = observations[index - 1];
              return ObservationCard(
                observation: observation,
                onTap: () => context.push('/observation/${observation.id}'),
              );
            },
          );
        },
        loading: () => const LoadingStateWidget(),
        error: (e, _) => ErrorStateWidget(
          message: '$e',
          onRetry: () => ref.invalidate(_observationsByTagProvider(tag)),
        ),
      ),
    );
  }
}
