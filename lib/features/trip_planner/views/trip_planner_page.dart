import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/directions_utils.dart';
import '../../../core/utils/format_utils.dart';
import '../../map/viewmodels/map_viewmodel.dart';
import '../../observation/models/observation_model.dart';
import '../../observation/services/category_service.dart';
import '../models/route_preferences.dart';
import '../utils/personalized_route_mapper.dart';
import '../viewmodels/personalized_trip_viewmodel.dart';
import '../widgets/route_insight_widgets.dart';
import '../widgets/trip_route_preview.dart';
import '../models/trip_plan.dart';

/// "45 phút", "1 giờ", "1 giờ 30 phút".
String _timeLabel(int minutes) {
  if (minutes < 60) return '$minutes phút';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '$h giờ' : '$h giờ $m phút';
}

IconData _transportIcon(TransportMode mode) {
  switch (mode) {
    case TransportMode.walk:
      return Icons.directions_walk;
    case TransportMode.motorbike:
      return Icons.two_wheeler;
    case TransportMode.car:
      return Icons.directions_car;
  }
}

/// Lên kế hoạch khám phá — lộ trình CÁ NHÂN HÓA do AI lập.
///
/// Mở qua Navigator.push trực tiếp (không cần route riêng trong
/// go_router, không cần tham số đường dẫn), giống cách ThenAndNowPage/
/// EditObservationPage đã làm.
///
/// Toàn bộ trạng thái và logic nằm ở [PersonalizedTripViewModel]; màn
/// hình chỉ hiển thị: form yêu cầu khi chưa có kết quả, và kết quả (kèm
/// hồ sơ sở thích + lý do từng điểm) khi đã có.
class TripPlannerPage extends ConsumerWidget {
  const TripPlannerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Giữ mapObservationsProvider "sống" trong lúc màn này mở, để lúc
    // bấm "Tạo lộ trình" luôn có dữ liệu sẵn sàng thay vì phải tự chờ
    // fetch từ đầu.
    ref.watch(mapObservationsProvider);
    final state = ref.watch(personalizedTripViewModelProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Lên kế hoạch khám phá')),
      body:
          state.hasResult ? _ResultView(state: state) : _FormView(state: state),
    );
  }
}

// ---------------------------------------------------------------------
// FORM
// ---------------------------------------------------------------------
class _FormView extends ConsumerWidget {
  final PersonalizedTripState state;

  const _FormView({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(personalizedTripViewModelProvider.notifier);
    final prefs = state.preferences;
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final observations = ref.watch(mapObservationsProvider).valueOrNull ?? [];
    final theme = Theme.of(context);

    void update(RoutePreferences next) => notifier.setPreferences(next);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.06),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome,
                  color: AppColors.primary, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Cho AI biết bạn đi bằng gì, có bao nhiêu thời gian và thích '
                  'gì, AI sẽ chọn và sắp xếp các điểm dừng sao cho hợp gu nhất. '
                  'AI cũng học từ các bài bạn đã đăng và đã lưu.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // ---- Phương tiện ----
        const _SectionTitle('Bạn di chuyển bằng gì?'),
        const SizedBox(height: 10),
        _TransportSelector(
          selected: prefs.transport,
          onChanged: (v) => update(prefs.copyWith(transport: v)),
        ),
        const SizedBox(height: 24),

        // ---- Thời gian ----
        const _SectionTitle('Bạn có bao nhiêu thời gian?'),
        const SizedBox(height: 10),
        _SliderCard(
          icon: Icons.schedule,
          valueText: _timeLabel(prefs.timeBudgetMinutes),
          hint: 'Gồm cả thời gian di chuyển và dừng lại ngắm.',
          value: prefs.timeBudgetMinutes
              .clamp(kMinTimeBudgetMinutes, kMaxTimeBudgetMinutes)
              .toDouble(),
          min: kMinTimeBudgetMinutes.toDouble(),
          max: kMaxTimeBudgetMinutes.toDouble(),
          divisions: (kMaxTimeBudgetMinutes - kMinTimeBudgetMinutes) ~/
              kTimeBudgetStepMinutes,
          minLabel: _timeLabel(kMinTimeBudgetMinutes),
          maxLabel: _timeLabel(kMaxTimeBudgetMinutes),
          onChanged: (v) =>
              update(prefs.copyWith(timeBudgetMinutes: v.round())),
        ),
        const SizedBox(height: 24),

        // ---- Số điểm dừng ----
        const _SectionTitle('Tối đa bao nhiêu điểm dừng?'),
        const SizedBox(height: 10),
        _SliderCard(
          icon: Icons.place_outlined,
          valueText: '${prefs.maxStops} điểm dừng',
          hint: 'AI có thể chọn ít hơn nếu không đủ thời gian.',
          value: prefs.maxStops.clamp(kMinStops, kMaxStops).toDouble(),
          min: kMinStops.toDouble(),
          max: kMaxStops.toDouble(),
          divisions: kMaxStops - kMinStops,
          minLabel: '$kMinStops',
          maxLabel: '$kMaxStops',
          onChanged: (v) => update(prefs.copyWith(maxStops: v.round())),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Quay về điểm xuất phát'),
          subtitle: const Text('Tắt nếu bạn muốn kết thúc ở điểm dừng cuối.'),
          value: prefs.roundTrip,
          onChanged: (v) => update(prefs.copyWith(roundTrip: v)),
        ),
        const SizedBox(height: 16),

        // ---- Chủ đề ----
        const _SectionTitle(
          'Bạn thích chủ đề nào? (tùy chọn)',
          subtitle: 'Không chọn gì: AI tự suy ra từ các bài bạn đã đăng/lưu.',
        ),
        const SizedBox(height: 8),
        categoriesAsync.when(
          data: (categories) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: categories.map((c) {
              final selected = prefs.categoryIds.contains(c.id);
              return FilterChip(
                label: Text('${c.icon} ${c.name}'),
                selected: selected,
                onSelected: (value) {
                  final next = {...prefs.categoryIds};
                  if (value) {
                    next.add(c.id);
                  } else {
                    next.remove(c.id);
                  }
                  update(prefs.copyWith(categoryIds: next));
                },
                selectedColor: AppColors.primary.withOpacity(0.18),
                labelStyle: TextStyle(
                  color: selected ? AppColors.primaryDark : null,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              );
            }).toList(),
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Lỗi tải danh mục: $e'),
        ),
        const SizedBox(height: 24),

        // ---- Thẻ tự nhập ----
        _SectionTitle(
          'Thẻ bạn quan tâm (tùy chọn)',
          subtitle: 'Tự gõ thẻ rồi nhấn Enter. Thẻ chỉ có tác dụng khi đã có '
              'bài đăng dùng đúng thẻ đó (tối đa $kMaxRouteTags thẻ).',
        ),
        const SizedBox(height: 8),
        _TagPicker(
          selected: prefs.tags,
          observations: observations,
          onChanged: (next) => update(prefs.copyWith(tags: next)),
        ),
        const SizedBox(height: 24),

        // ---- Độ hiếm ----
        const _SectionTitle('Độ hiếm ưa thích'),
        const SizedBox(height: 8),
        _OptionChips<RarityPreference>(
          values: RarityPreference.values,
          selected: prefs.rarity,
          labelOf: (r) => r.label,
          onSelected: (v) => update(prefs.copyWith(rarity: v)),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Ưu tiên chỗ bạn chưa ghi nhận'),
          subtitle: const Text('Tránh lặp lại những nơi bạn đã đăng.'),
          value: prefs.preferNewPlaces,
          onChanged: (v) => update(prefs.copyWith(preferNewPlaces: v)),
        ),
        const SizedBox(height: 20),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: state.isPlanning ? null : () => notifier.generate(),
            icon: state.isPlanning
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.auto_awesome),
            label: Text(
                state.isPlanning ? 'AI đang lập lộ trình...' : 'Tạo lộ trình'),
          ),
        ),
        if (state.errorMessage != null) ...[
          const SizedBox(height: 12),
          Text(
            state.errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.error, fontSize: 13),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------
// KẾT QUẢ
// ---------------------------------------------------------------------
class _ResultView extends ConsumerWidget {
  final PersonalizedTripState state;

  const _ResultView({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = state.plan!;
    final start = state.start!;
    final ai = state.ai;
    final transport = state.preferences.transport;
    final theme = Theme.of(context);

    final stats = <({IconData icon, String value, String label})>[
      (
        icon: Icons.place_outlined,
        value: '${plan.stops.length}',
        label: 'Điểm dừng',
      ),
      (
        icon: Icons.route_outlined,
        value: formatDistance(plan.totalDistanceMeters),
        label: 'Quãng đường',
      ),
      (
        icon: Icons.timer_outlined,
        value: formatDuration(plan.estimatedTotalDuration),
        label: 'Thời gian',
      ),
      if (ai != null)
        (
          icon: Icons.favorite_outline,
          value: '${ai.route.avgMatchPercent}%',
          label: 'Hợp gu TB',
        ),
    ];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AiSourceBadge(personalized: ai != null),
              TransportBadge(transport: transport),
            ],
          ),
        ),
        if (state.notice != null) ...[
          const SizedBox(height: 10),
          RouteNoticeBanner(message: state.notice!),
        ],
        const SizedBox(height: 12),
        TripRoutePreview(start: start, plan: plan),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Row(
            children: [
              for (var i = 0; i < stats.length; i++) ...[
                if (i > 0)
                  Container(width: 1, height: 36, color: theme.dividerColor),
                Expanded(
                  child: _StatItem(
                    icon: stats[i].icon,
                    value: stats[i].value,
                    label: stats[i].label,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (ai != null) ...[
          const SizedBox(height: 16),
          TasteProfileCard(profile: ai.profile),
        ],
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => openMultiStopDirections(
              context,
              originLat: start.latitude,
              originLng: start.longitude,
              travelMode: transport.googleTravelMode,
              stops: plan.stops
                  .map((s) => (
                        latitude: s.observation.latitude,
                        longitude: s.observation.longitude,
                      ))
                  .toList(),
            ),
            icon: const Icon(Icons.map_outlined, size: 18),
            label: const Text('Mở toàn bộ lộ trình trên Google Maps'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () =>
                ref.read(personalizedTripViewModelProvider.notifier).reset(),
            child: const Text('Lập lộ trình khác'),
          ),
        ),
        const SizedBox(height: 24),
        Text('Các điểm dừng', style: theme.textTheme.titleMedium),
        if (ai != null) ...[
          const SizedBox(height: 4),
          Text(
            'Mỗi điểm kèm lý do AI chọn nó.',
            style: theme.textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 12),
        for (var i = 0; i < plan.stops.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PersonalizedStopTile(
              label: stopLetter(i),
              stop: plan.stops[i],
              transport: transport,
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// WIDGET NHỎ DÙNG CHUNG TRONG TRANG
// ---------------------------------------------------------------------
class _SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;

  const _SectionTitle(this.title, {this.subtitle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleSmall),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }
}

/// Hàng ChoiceChip chọn 1 trong nhiều giá trị.
class _OptionChips<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;

  const _OptionChips({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: values.map((value) {
        final isSelected = value == selected;
        return ChoiceChip(
          label: Text(labelOf(value)),
          selected: isSelected,
          onSelected: (_) => onSelected(value),
          selectedColor: AppColors.primary.withOpacity(0.18),
          labelStyle: TextStyle(
            color: isSelected ? AppColors.primaryDark : null,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
        );
      }).toList(),
    );
  }
}

/// 3 thẻ lớn có biểu tượng để chọn phương tiện: đi bộ / xe máy / ô tô.
/// Dùng thẻ lớn thay vì chip nhỏ vì chỉ có 3 lựa chọn loại trừ nhau, mỗi
/// lựa chọn có biểu tượng dễ nhận ra và cần chỗ ghi tốc độ ước lượng.
class _TransportSelector extends StatelessWidget {
  final TransportMode selected;
  final ValueChanged<TransportMode> onChanged;

  const _TransportSelector({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const modes = TransportMode.values;

    return Row(
      children: [
        for (var i = 0; i < modes.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _TransportCard(
              mode: modes[i],
              isSelected: modes[i] == selected,
              onTap: () => onChanged(modes[i]),
              theme: theme,
            ),
          ),
        ],
      ],
    );
  }
}

class _TransportCard extends StatelessWidget {
  final TransportMode mode;
  final bool isSelected;
  final VoidCallback onTap;
  final ThemeData theme;

  const _TransportCard({
    required this.mode,
    required this.isSelected,
    required this.onTap,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(14);
    return Material(
      color: isSelected
          ? AppColors.primary.withOpacity(0.12)
          : theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: borderRadius,
        side: BorderSide(
          color: isSelected ? AppColors.primary : theme.dividerColor,
          width: isSelected ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _transportIcon(mode),
                size: 28,
                color: isSelected ? AppColors.primary : null,
              ),
              const SizedBox(height: 6),
              Text(
                mode.label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? AppColors.primaryDark : null,
                ),
              ),
              const SizedBox(height: 2),
              Text(mode.speedLabel, style: theme.textTheme.labelSmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// Khung có số lớn ở trên + thanh trượt ở dưới — dùng cho thời gian và
/// số điểm dừng. Số lớn cho biết giá trị đang chọn ngay lúc kéo; các
/// vạch chia (divisions) giúp thanh trượt "bám" vào các mốc hợp lý.
class _SliderCard extends StatelessWidget {
  final IconData icon;
  final String valueText;
  final String hint;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String minLabel;
  final String maxLabel;
  final ValueChanged<double> onChanged;

  const _SliderCard({
    required this.icon,
    required this.valueText,
    required this.hint,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.minLabel,
    required this.maxLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 22, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                valueText,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(hint, style: theme.textTheme.bodySmall),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            label: valueText,
            activeColor: AppColors.primary,
            onChanged: onChanged,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(minLabel, style: theme.textTheme.labelSmall),
                Text(maxLabel, style: theme.textTheme.labelSmall),
              ],
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// Ô tự nhập thẻ: gõ rồi nhấn Enter (hoặc dấu phẩy) để thêm.
///
/// - Thẻ được chuẩn hóa giống lúc đăng bài (chữ thường, '_' thay khoảng
///   trắng, bỏ '#') để khớp được với thẻ đã lưu.
/// - Khi gõ, gợi ý các thẻ ĐÃ CÓ trong dữ liệu (kèm số địa điểm) để
///   tránh gõ sai chính tả — nhưng vẫn cho thêm thẻ bất kỳ.
/// - Thẻ chưa có địa điểm nào dùng được đánh dấu ⚠ vì AI sẽ không tìm
///   thấy gì khớp với thẻ đó.
class _TagPicker extends StatefulWidget {
  final Set<String> selected;
  final List<ObservationModel> observations;
  final ValueChanged<Set<String>> onChanged;

  const _TagPicker({
    required this.selected,
    required this.observations,
    required this.onChanged,
  });

  @override
  State<_TagPicker> createState() => _TagPickerState();
}

class _TagPickerState extends State<_TagPicker> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _addAll(Iterable<String> rawTags) {
    final next = {...widget.selected};
    for (final raw in rawTags) {
      final tag = normalizeTagInput(raw);
      if (tag.isEmpty || next.length >= kMaxRouteTags) continue;
      next.add(tag);
    }
    if (next.length != widget.selected.length) widget.onChanged(next);
  }

  void _submit() {
    _addAll([_controller.text]);
    _controller.clear();
    setState(() {});
  }

  void _onTextChanged(String value) {
    if (value.contains(',')) {
      _addAll(value.split(','));
      _controller.clear();
    }
    setState(() {});
  }

  void _remove(String tag) {
    widget.onChanged({...widget.selected}..remove(tag));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final counts = tagUsageCounts(widget.observations);
    final query = normalizeTagInput(_controller.text);
    final isFull = widget.selected.length >= kMaxRouteTags;

    final suggestions = query.isEmpty
        ? <MapEntry<String, int>>[]
        : (counts.entries
                .where((e) =>
                    e.key.contains(query) && !widget.selected.contains(e.key))
                .toList()
              ..sort((a, b) {
                final byCount = b.value.compareTo(a.value);
                return byCount != 0 ? byCount : a.key.compareTo(b.key);
              }))
            .take(6)
            .toList();

    final hasUnmatched = widget.selected.any((t) => (counts[t] ?? 0) == 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _controller,
          enabled: !isFull,
          textInputAction: TextInputAction.done,
          onChanged: _onTextChanged,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: isFull
                ? 'Đã đủ $kMaxRouteTags thẻ'
                : 'Gõ thẻ rồi nhấn Enter, vd: phố_cổ',
            prefixIcon: const Icon(Icons.tag),
            suffixIcon: _controller.text.trim().isEmpty
                ? null
                : IconButton(
                    icon:
                        const Icon(Icons.add_circle, color: AppColors.primary),
                    tooltip: 'Thêm thẻ',
                    onPressed: _submit,
                  ),
          ),
        ),
        if (suggestions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final s in suggestions)
                ActionChip(
                  label: Text('#${s.key} · ${s.value}'),
                  onPressed: () {
                    _addAll([s.key]);
                    _controller.clear();
                    setState(() {});
                  },
                ),
            ],
          ),
        ],
        if (widget.selected.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final tag in widget.selected)
                InputChip(
                  avatar: (counts[tag] ?? 0) == 0
                      ? const Icon(Icons.warning_amber_rounded,
                          size: 16, color: AppColors.warning)
                      : null,
                  label: Text('#$tag · ${counts[tag] ?? 0}'),
                  onDeleted: () => _remove(tag),
                  backgroundColor: AppColors.primary.withOpacity(0.12),
                ),
            ],
          ),
        ],
        if (hasUnmatched) ...[
          const SizedBox(height: 6),
          Text(
            'Thẻ có dấu ⚠ chưa có bài đăng nào dùng nên sẽ không ảnh hưởng '
            'đến lộ trình. Số sau tên thẻ là số địa điểm đang dùng thẻ đó.',
            style: theme.textTheme.bodySmall,
          ),
        ] else if (widget.selected.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Số sau tên thẻ là số địa điểm đang dùng thẻ đó.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _StatItem(
      {required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(height: 4),
        Text(value,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700)),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
