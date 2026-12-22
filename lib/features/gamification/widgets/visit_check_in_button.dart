import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../observation/models/observation_model.dart';
import '../providers/visit_providers.dart';
import '../repositories/gamification_repository.dart';
import 'gamification_dialogs.dart';

/// Nút "Đã đến" — người dùng bấm khi đã tới tận nơi của một Observation
/// để nhận XP và (nếu đủ điều kiện) mở khóa Achievement.
///
/// Quy tắc:
/// - Mỗi Observation chỉ check-in được 1 lần / user.
/// - Không hiện với chính người tạo Observation (đã nhận XP lúc tạo) và
///   khi chưa đăng nhập.
/// - Nếu [AppConstants.requireProximityForVisit] bật: phải đứng trong
///   bán kính [AppConstants.visitRadiusMeters] quanh Observation.
class VisitCheckInButton extends ConsumerStatefulWidget {
  final ObservationModel observation;

  const VisitCheckInButton({super.key, required this.observation});

  @override
  ConsumerState<VisitCheckInButton> createState() =>
      _VisitCheckInButtonState();
}

class _VisitCheckInButtonState extends ConsumerState<VisitCheckInButton> {
  bool _busy = false;

  Future<void> _onPressed() async {
    final user = ref.read(currentUserProvider).valueOrNull;
    if (user == null || _busy) return;

    setState(() => _busy = true);
    try {
      if (AppConstants.requireProximityForVisit) {
        final distance = await _distanceToObservation();
        if (distance > AppConstants.visitRadiusMeters) {
          _snack(
            'Bạn đang cách địa điểm này khoảng ${distance.round()} m. '
            'Hãy đến gần hơn (trong ${AppConstants.visitRadiusMeters.round()} m) '
            'rồi bấm lại nhé.',
          );
          return;
        }
      }

      final result =
          await ref.read(gamificationRepositoryProvider).checkInVisit(
                userId: user.id,
                observationId: widget.observation.id,
                rarity: widget.observation.rarity,
              );

      if (!mounted) return;
      if (result == null) {
        _snack('Bạn đã check-in địa điểm này rồi.');
        return;
      }

      _snack('Đã đến! +${result.xpGained} XP');
      await showGamificationCelebrations(context, result);
    } catch (e) {
      _snack('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Khoảng cách (mét) từ vị trí hiện tại tới Observation. Ném chuỗi
  /// lỗi thân thiện nếu không lấy được vị trí.
  Future<double> _distanceToObservation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) throw 'Vui lòng bật GPS/Dịch vụ vị trí.';

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw 'Bạn cần cấp quyền vị trí để check-in "Đã đến".';
    }

    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
    return Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      widget.observation.latitude,
      widget.observation.longitude,
    );
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    // Chưa đăng nhập hoặc là chính chủ Observation → không hiện nút.
    if (user == null || user.id == widget.observation.creatorId) {
      return const SizedBox.shrink();
    }

    final visitedAsync = ref.watch(isVisitedProvider(widget.observation.id));
    final visited = visitedAsync.valueOrNull ?? false;
    final xp = GamificationRepository.visitXpFor(widget.observation.rarity);

    if (visited) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: null,
          icon: const Icon(Icons.check_circle_rounded,
              size: 18, color: AppColors.success),
          label: const Text('Bạn đã đến đây'),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        // Chờ stream trạng thái tải xong để tránh nhấp nháy nút.
        onPressed: (_busy || visitedAsync.isLoading) ? null : _onPressed,
        icon: _busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.flag_rounded, size: 18),
        label: Text('Đã đến nơi này (+$xp XP)'),
      ),
    );
  }
}
