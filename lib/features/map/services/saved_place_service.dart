import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../models/saved_place_model.dart';

/// Lưu ghim cá nhân tại `users/{uid}/saved_places/{id}` — cùng kiểu với
/// `users/{uid}/bookmarks` nên dữ liệu luôn thuộc riêng từng người dùng.
class SavedPlaceService {
  final FirebaseFirestore _firestore;

  SavedPlaceService(this._firestore);

  CollectionReference<Map<String, dynamic>> _ref(String userId) {
    return _firestore
        .collection(FirestoreCollections.users)
        .doc(userId)
        .collection('saved_places');
  }

  Stream<List<SavedPlaceModel>> watchSavedPlaces(String userId) {
    return _ref(userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => SavedPlaceModel.fromMap(d.id, d.data()))
            .toList());
  }

  /// Tạo mới nếu [place.id] rỗng, ngược lại cập nhật theo id.
  Future<void> save(String userId, SavedPlaceModel place) async {
    try {
      if (place.id.isEmpty) {
        await _ref(userId).add(place.toMap());
      } else {
        await _ref(userId).doc(place.id).set(place.toMap());
      }
    } catch (e) {
      throw AppException('Không thể lưu ghim: $e');
    }
  }

  Future<void> delete(String userId, String placeId) async {
    try {
      await _ref(userId).doc(placeId).delete();
    } catch (e) {
      throw AppException('Không thể xóa ghim: $e');
    }
  }
}

final savedPlaceServiceProvider = Provider<SavedPlaceService>((ref) {
  return SavedPlaceService(ref.watch(firestoreProvider));
});

/// Danh sách ghim của người dùng hiện tại (rỗng nếu chưa đăng nhập).
final savedPlacesProvider =
    StreamProvider.autoDispose<List<SavedPlaceModel>>((ref) {
  final currentUser = ref.watch(currentUserProvider).valueOrNull;
  if (currentUser == null) return Stream.value(<SavedPlaceModel>[]);
  return ref.watch(savedPlaceServiceProvider).watchSavedPlaces(currentUser.id);
});
