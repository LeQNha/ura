import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/services/nominatim_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/widgets/directions_button.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../models/saved_place_model.dart';
import '../services/saved_place_service.dart';

/// Mở bottom sheet ghim địa điểm.
///
/// - [existing] == null → đang ghim MỚI tại [point].
/// - [existing] != null → xem/sửa/xóa một ghim đã lưu.
///
/// Trả về `true` nếu ghim đã được lưu hoặc xóa (để màn bản đồ bỏ ghim đỏ
/// tạm), ngược lại `null`/`false`.
Future<bool?> showSavePlaceSheet(
  BuildContext context, {
  required LatLng point,
  SavedPlaceModel? existing,
  double? distanceMeters,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _SavePlaceSheet(
      point: point,
      existing: existing,
      distanceMeters: distanceMeters,
    ),
  );
}

class _SavePlaceSheet extends ConsumerStatefulWidget {
  final LatLng point;
  final SavedPlaceModel? existing;
  final double? distanceMeters;

  const _SavePlaceSheet({
    required this.point,
    required this.existing,
    required this.distanceMeters,
  });

  @override
  ConsumerState<_SavePlaceSheet> createState() => _SavePlaceSheetState();
}

class _SavePlaceSheetState extends ConsumerState<_SavePlaceSheet> {
  late String _type;
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  String? _address;
  bool _loadingAddress = false;
  bool _saving = false;
  bool _deleting = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? SavedPlaceType.wantToVisit;
    _titleController = TextEditingController(text: e?.title ?? '');
    _noteController = TextEditingController(text: e?.note ?? '');
    _address = e?.address;
    if (_address == null) _loadAddress();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadAddress() async {
    setState(() => _loadingAddress = true);
    final result = await ref.read(nominatimServiceProvider).reverseGeocode(
          latitude: widget.point.latitude,
          longitude: widget.point.longitude,
        );
    if (!mounted) return;
    setState(() {
      _address = result;
      _loadingAddress = false;
    });
  }

  Future<void> _save() async {
    final user = ref.read(currentUserProvider).valueOrNull;
    if (user == null || _saving) return;

    setState(() => _saving = true);
    try {
      final place = SavedPlaceModel(
        id: widget.existing?.id ?? '',
        latitude: widget.point.latitude,
        longitude: widget.point.longitude,
        type: _type,
        title: _titleController.text.trim(),
        note: _noteController.text.trim(),
        address: _address,
        createdAt: widget.existing?.createdAt ?? DateTime.now(),
      );
      await ref.read(savedPlaceServiceProvider).save(user.id, place);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _delete() async {
    final user = ref.read(currentUserProvider).valueOrNull;
    final existing = widget.existing;
    if (user == null || existing == null || _deleting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Xóa ghim này?'),
        content: const Text('Ghim sẽ bị xóa khỏi danh sách địa điểm của bạn.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await ref.read(savedPlaceServiceProvider).delete(user.id, existing.id);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final tint = SavedPlaceType.color(_type);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + bottomInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderOf(brightness),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: tint.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(SavedPlaceType.icon(_type), color: tint),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isEditing ? 'Địa điểm đã ghim' : 'Ghim địa điểm',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 3),
                      if (_loadingAddress)
                        Text('Đang tìm địa chỉ...',
                            style: theme.textTheme.bodySmall)
                      else
                        Text(
                          _address ??
                              '${widget.point.latitude.toStringAsFixed(5)}, '
                                  '${widget.point.longitude.toStringAsFixed(5)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (widget.distanceMeters != null) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMutedOf(brightness),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.near_me_rounded,
                        size: 14, color: AppColors.textSecondaryOf(brightness)),
                    const SizedBox(width: 5),
                    Text(
                      'Cách bạn ${formatDistance(widget.distanceMeters!)}',
                      style: theme.textTheme.labelMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            Text('Đánh dấu là', style: theme.textTheme.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: SavedPlaceType.all
                  .map((t) => _TypeChip(
                        type: t,
                        selected: t == _type,
                        onTap: () => setState(() => _type = t),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleController,
              maxLength: 60,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'Đặt tên (tuỳ chọn)',
                prefixIcon: Icon(Icons.label_outline_rounded),
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              maxLength: 200,
              maxLines: 3,
              minLines: 2,
              decoration: const InputDecoration(
                hintText: 'Ghi chú cho riêng bạn (tuỳ chọn)',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),
            const SizedBox(height: 8),
            // Nhắc rõ quy tắc: ghim ≠ Observation.
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.info.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 18, color: AppColors.info),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Ghim chỉ để bạn nhớ địa điểm. Muốn tạo Observation, '
                      'bạn cần có mặt tại nơi đó.',
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GradientButton(
              label: _isEditing ? 'Cập nhật ghim' : 'Lưu ghim',
              icon: Icons.push_pin_rounded,
              isLoading: _saving,
              onPressed: (_saving || _deleting) ? null : _save,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DirectionsButton(
                    latitude: widget.point.latitude,
                    longitude: widget.point.longitude,
                  ),
                ),
                if (_isEditing) ...[
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: (_saving || _deleting) ? null : _delete,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 52),
                      foregroundColor: AppColors.error,
                      side: BorderSide(
                        color: AppColors.error.withOpacity(0.6),
                        width: 1.4,
                      ),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Xóa'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  final String type;
  final bool selected;
  final VoidCallback onTap;

  const _TypeChip({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final color = SavedPlaceType.color(type);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? color.withOpacity(0.15)
              : AppColors.surfaceMutedOf(brightness),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              SavedPlaceType.icon(type),
              size: 16,
              color: selected ? color : AppColors.textSecondaryOf(brightness),
            ),
            const SizedBox(width: 6),
            Text(
              SavedPlaceType.label(type),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? color : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mở danh sách tất cả ghim của người dùng. Chọn 1 ghim → gọi [onSelect].
Future<void> showSavedPlacesListSheet(
  BuildContext context, {
  required ValueChanged<SavedPlaceModel> onSelect,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _SavedPlacesList(
      onSelect: (place) {
        Navigator.pop(ctx);
        onSelect(place);
      },
    ),
  );
}

class _SavedPlacesList extends ConsumerWidget {
  final ValueChanged<SavedPlaceModel> onSelect;

  const _SavedPlacesList({required this.onSelect});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final placesAsync = ref.watch(savedPlacesProvider);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderOf(brightness),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Địa điểm đã ghim',
                        style: theme.textTheme.titleLarge),
                  ),
                  Text(
                    '${placesAsync.valueOrNull?.length ?? 0} ghim',
                    style: theme.textTheme.labelMedium,
                  ),
                ],
              ),
            ),
            Flexible(
              child: placesAsync.when(
                data: (places) {
                  if (places.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(32, 24, 32, 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.touch_app_rounded,
                              size: 40,
                              color: AppColors.textSecondaryOf(brightness)),
                          const SizedBox(height: 12),
                          Text(
                            'Chưa có ghim nào',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Nhấn giữ vào một vị trí bất kỳ trên bản đồ để ghim địa điểm bạn muốn đến.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(height: 1.45),
                          ),
                        ],
                      ),
                    );
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    itemCount: places.length,
                    itemBuilder: (context, index) {
                      final place = places[index];
                      final color = SavedPlaceType.color(place.type);
                      return ListTile(
                        onTap: () => onSelect(place),
                        leading: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.13),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(SavedPlaceType.icon(place.type),
                              size: 21, color: color),
                        ),
                        title: Text(
                          place.displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          place.note.isNotEmpty
                              ? place.note
                              : (place.address ??
                                  SavedPlaceType.label(place.type)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing:
                            const Icon(Icons.chevron_right_rounded, size: 20),
                      );
                    },
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Không tải được danh sách ghim: $e'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
