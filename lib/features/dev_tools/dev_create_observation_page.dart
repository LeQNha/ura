import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/nominatim_service.dart';
import '../../core/theme/app_colors.dart';
import '../auth/viewmodels/auth_viewmodel.dart';
import '../observation/models/category_model.dart';
import '../gamification/repositories/gamification_repository.dart';
import '../observation/repositories/observation_repository.dart';
import '../observation/services/category_service.dart';
import '../observation/widgets/photo_picker_section.dart';
import '../observation/widgets/rarity_badge.dart';
import '../observation/widgets/tag_input.dart';

/// ⚠️ CÔNG CỤ PHỤ (DEV TOOL) — form tạo Observation 1 trang tại tọa độ
/// do người dùng nhấn giữ trên bản đồ (xem dev_quick_add_toggle.dart).
///
/// Khác với luồng chính thức (4 bước, lấy GPS thật):
///   - Tọa độ lấy từ điểm nhấn giữ, không cần có mặt tại chỗ.
///   - Gom ảnh/thông tin vào 1 trang cho nhanh.
///   - KHÔNG kiểm tra trùng lặp. Có cộng XP/Achievement như luồng thật.
///
/// Vẫn dùng ĐÚNG `ObservationRepository.createObservation` như luồng
/// thật, nên dữ liệu tạo ra (ảnh Cloudinary, Firestore) giống hệt.
///
/// Trả về `true` qua Navigator.pop nếu đã tạo thành công.
class DevCreateObservationPage extends ConsumerStatefulWidget {
  final double latitude;
  final double longitude;

  const DevCreateObservationPage({
    super.key,
    required this.latitude,
    required this.longitude,
  });

  @override
  ConsumerState<DevCreateObservationPage> createState() =>
      _DevCreateObservationPageState();
}

class _DevCreateObservationPageState
    extends ConsumerState<DevCreateObservationPage> {
  // Controller giữ cố định trong State để không làm gãy việc gõ dấu
  // tiếng Việt (IME composing) — giống các form còn lại của app.
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _addressController = TextEditingController();

  final List<File> _photos = [];
  final List<String> _tags = [];
  CategoryModel? _category;
  String _rarity = ObservationRarity.common;
  DateTime _observedAt = DateTime.now();

  bool _loadingAddress = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadAddress();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  /// Điền sẵn địa chỉ (reverse geocode, best-effort) — vẫn sửa tay được.
  Future<void> _loadAddress() async {
    final address = await ref.read(nominatimServiceProvider).reverseGeocode(
          latitude: widget.latitude,
          longitude: widget.longitude,
        );
    if (!mounted) return;
    setState(() {
      _loadingAddress = false;
      if (address != null && _addressController.text.trim().isEmpty) {
        _addressController.text = address;
      }
    });
  }

  void _addPhotos(List<File> picked) {
    final combined = [..._photos, ...picked];
    setState(() {
      _photos
        ..clear()
        ..addAll(combined.length > AppConstants.maxPhotosPerObservation
            ? combined.sublist(0, AppConstants.maxPhotosPerObservation)
            : combined);
    });
  }

  void _addTag(String tag) {
    // Chuẩn hóa giống create_observation_viewmodel.addTag.
    final normalized = tag.trim().toLowerCase().replaceAll(' ', '_');
    if (normalized.isEmpty || _tags.contains(normalized)) return;
    setState(() => _tags.add(normalized));
  }

  bool get _canSubmit =>
      _photos.length >= AppConstants.minPhotosPerObservation &&
      _titleController.text.trim().isNotEmpty &&
      _category != null;

  Future<void> _submit() async {
    final user = ref.read(currentUserProvider).valueOrNull;
    if (user == null) {
      _showMessage('Chưa đăng nhập.');
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ref.read(observationRepositoryProvider).createObservation(
            creator: user,
            photoFiles: _photos,
            title: _titleController.text,
            description: _descriptionController.text,
            category: _category!,
            tags: _tags,
            latitude: widget.latitude,
            longitude: widget.longitude,
            address: _addressController.text.trim().isEmpty
                ? null
                : _addressController.text.trim(),
            observedAt: _observedAt,
            rarity: _rarity,
          );
      try {
        await ref
            .read(gamificationRepositoryProvider)
            .awardXpForObservation(user.id, _rarity);
      } catch (e) {
        debugPrint('Không cộng được XP: $e');
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
      // Hiện thông báo trên màn Bản đồ phía sau.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('Đã thêm Observation "${_titleController.text.trim()}".')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showMessage('Không thể tạo Observation: $e');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoriesAsync = ref.watch(categoriesStreamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Thêm nhanh Observation (dev)')),
      body: AbsorbPointer(
        // Khóa form trong lúc đang tải ảnh lên, tránh sửa dở giữa chừng.
        absorbing: _isSubmitting,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // ---- Vị trí ----
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.deepPurple.withOpacity(0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on, color: Colors.deepPurple),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.latitude.toStringAsFixed(6)}, '
                          '${widget.longitude.toStringAsFixed(6)}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          'Điểm bạn vừa nhấn giữ trên bản đồ',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _addressController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Địa chỉ (tự điền, có thể sửa)',
                suffixIcon: _loadingAddress
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 20),

            // ---- Ảnh ----
            Text('Ảnh * (tối đa ${AppConstants.maxPhotosPerObservation})',
                style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            PhotoPickerSection(
              photos: _photos,
              onPhotosPicked: _addPhotos,
              onRemove: (i) => setState(() => _photos.removeAt(i)),
            ),
            const SizedBox(height: 20),

            // ---- Thông tin ----
            TextField(
              controller: _titleController,
              maxLength: AppConstants.titleMaxLength,
              decoration: const InputDecoration(labelText: 'Tiêu đề *'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              maxLength: AppConstants.descriptionMaxLength,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Mô tả (tùy chọn)',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 16),
            Text('Danh mục *', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            categoriesAsync.when(
              data: (categories) => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: categories.map((cat) {
                  final selected = _category?.id == cat.id;
                  return ChoiceChip(
                    label: Text('${cat.icon} ${cat.name}'),
                    selected: selected,
                    onSelected: (_) => setState(() => _category = cat),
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
            const SizedBox(height: 20),
            Text('Tag', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            TagInput(
              tags: _tags,
              onAdd: _addTag,
              onRemove: (t) => setState(() => _tags.remove(t)),
            ),
            const SizedBox(height: 20),
            Text('Độ hiếm', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ObservationRarity.values.map((r) {
                final selected = _rarity == r;
                return GestureDetector(
                  onTap: () => setState(() => _rarity = r),
                  child: Opacity(
                    opacity: selected ? 1 : 0.45,
                    child: RarityBadge(rarity: r),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            Text('Thời điểm quan sát', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _observedAt,
                    firstDate:
                        DateTime.now().subtract(const Duration(days: 365 * 5)),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) setState(() => _observedAt = picked);
                },
                icon: const Icon(Icons.event_outlined, size: 18),
                label: Text(DateFormat('dd/MM/yyyy').format(_observedAt)),
              ),
            ),
            const SizedBox(height: 28),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: (_canSubmit && !_isSubmitting) ? _submit : null,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.cloud_upload_outlined),
                label: Text(_isSubmitting
                    ? 'Đang tải ảnh và lưu...'
                    : 'Thêm Observation'),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
