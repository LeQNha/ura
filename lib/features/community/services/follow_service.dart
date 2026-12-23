import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../core/providers/firebase_providers.dart';

/// FollowService — quan hệ Follow lưu ở 2 subcollection song song:
/// `users/{me}/following/{targetId}` và `users/{target}/followers/{myId}`.
///
/// Lý do lưu 2 chiều thay vì 1: Firestore không hỗ trợ query kiểu SQL
/// JOIN. Nếu chỉ lưu 1 chiều (vd chỉ "following"), muốn biết "ai đang
/// follow tôi" sẽ phải quét TOÀN BỘ user khác — không khả thi. Lưu cả
/// 2 chiều giúp cả 2 câu hỏi ("tôi follow ai" / "ai follow tôi") đều
/// chỉ cần đọc thẳng 1 subcollection, đổi lại phải ghi 2 lần mỗi khi
/// follow/unfollow (chấp nhận được, thao tác này không xảy ra thường
/// xuyên như like/comment).
class FollowService {
  final FirebaseFirestore _firestore;

  FollowService(this._firestore);

  DocumentReference<Map<String, dynamic>> _userRef(String userId) =>
      _firestore.collection(FirestoreCollections.users).doc(userId);

  DocumentReference<Map<String, dynamic>> _followingRef(
    String userId,
    String targetId,
  ) =>
      _userRef(userId).collection('following').doc(targetId);

  DocumentReference<Map<String, dynamic>> _followerRef(
    String userId,
    String followerId,
  ) =>
      _userRef(userId).collection('followers').doc(followerId);

  Stream<bool> watchIsFollowing(String currentUserId, String targetUserId) {
    return _followingRef(currentUserId, targetUserId)
        .snapshots()
        .map((doc) => doc.exists);
  }

  /// Danh sách id những người đang theo dõi [userId], mới nhất trước.
  /// Realtime — số "Người theo dõi" trên profile cũng lấy từ đây.
  Stream<List<String>> watchFollowerIds(String userId) {
    return _userRef(userId)
        .collection('followers')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toList());
  }

  /// Danh sách id những người mà [userId] đang theo dõi, mới nhất trước.
  Stream<List<String>> watchFollowingIds(String userId) {
    return _userRef(userId)
        .collection('following')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toList());
  }

  /// Theo dõi / bỏ theo dõi.
  ///
  /// Chỉ ghi 2 document mà Security Rules cho phép người bấm nút được
  /// ghi: `users/{tôi}/following/{họ}` và `users/{họ}/followers/{tôi}`.
  /// KHÔNG còn cập nhật `followerCount`/`followingCount` trên document
  /// `users` — ghi lên document của NGƯỜI KHÁC bị rules chặn (đó chính
  /// là lỗi "caller does not have permission"), và bộ đếm lưu sẵn như
  /// vậy cũng dễ lệch. Số lượng giờ được đếm trực tiếp từ 2 subcollection.
  Future<void> toggleFollow(String currentUserId, String targetUserId) async {
    if (currentUserId == targetUserId) {
      throw const AppException('Không thể tự theo dõi chính mình.');
    }

    final followingRef = _followingRef(currentUserId, targetUserId);
    final followerRef = _followerRef(targetUserId, currentUserId);

    try {
      await _firestore.runTransaction((tx) async {
        final followingDoc = await tx.get(followingRef);

        if (followingDoc.exists) {
          tx.delete(followingRef);
          tx.delete(followerRef);
        } else {
          final now = Timestamp.fromDate(DateTime.now());
          tx.set(followingRef, {'createdAt': now});
          tx.set(followerRef, {'createdAt': now});
        }
      });
    } catch (e) {
      throw AppException('Không thể cập nhật theo dõi: $e');
    }
  }
}

final followServiceProvider = Provider<FollowService>((ref) {
  return FollowService(ref.watch(firestoreProvider));
});
