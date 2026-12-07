import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// Loại ghim cá nhân. Chỉ là nhãn để người dùng tự nhớ — KHÔNG liên quan
/// tới Observation: ghim không bao giờ tự biến thành Observation, muốn tạo
/// Observation người dùng phải có mặt tại địa điểm đó.
class SavedPlaceType {
  SavedPlaceType._();

  static const String wantToVisit = 'want_to_visit';
  static const String favorite = 'favorite';
  static const String research = 'research';
  static const String photoSpot = 'photo_spot';
  static const String note = 'note';

  static const List<String> all = [
    wantToVisit,
    favorite,
    research,
    photoSpot,
    note,
  ];

  static String label(String type) {
    switch (type) {
      case favorite:
        return 'Yêu thích';
      case research:
        return 'Cần tìm hiểu';
      case photoSpot:
        return 'Chụp ảnh đẹp';
      case note:
        return 'Ghi chú';
      case wantToVisit:
      default:
        return 'Muốn đến';
    }
  }

  static IconData icon(String type) {
    switch (type) {
      case favorite:
        return Icons.favorite_rounded;
      case research:
        return Icons.travel_explore_rounded;
      case photoSpot:
        return Icons.photo_camera_rounded;
      case note:
        return Icons.edit_note_rounded;
      case wantToVisit:
      default:
        return Icons.flag_rounded;
    }
  }

  static Color color(String type) {
    switch (type) {
      case favorite:
        return AppColors.error;
      case research:
        return AppColors.rarityRare;
      case photoSpot:
        return AppColors.accent;
      case note:
        return const Color(0xFF8E5BD6);
      case wantToVisit:
      default:
        return AppColors.primary;
    }
  }
}

/// Một địa điểm người dùng tự ghim trên bản đồ (lưu riêng từng người).
class SavedPlaceModel {
  final String id;
  final double latitude;
  final double longitude;
  final String type;
  final String title;
  final String note;
  final String? address;
  final DateTime createdAt;

  const SavedPlaceModel({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.type,
    required this.title,
    required this.note,
    required this.createdAt,
    this.address,
  });

  /// Tên hiển thị: ưu tiên tên người dùng đặt, không có thì dùng tên loại.
  String get displayTitle =>
      title.trim().isNotEmpty ? title.trim() : SavedPlaceType.label(type);

  factory SavedPlaceModel.fromMap(String id, Map<String, dynamic> map) {
    final ts = map['createdAt'];
    return SavedPlaceModel(
      id: id,
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
      type: map['type'] as String? ?? SavedPlaceType.wantToVisit,
      title: map['title'] as String? ?? '',
      note: map['note'] as String? ?? '',
      address: map['address'] as String?,
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'latitude': latitude,
      'longitude': longitude,
      'type': type,
      'title': title,
      'note': note,
      'address': address,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
