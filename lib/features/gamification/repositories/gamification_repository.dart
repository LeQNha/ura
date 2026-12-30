import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/firebase_providers.dart';
import '../models/achievement_model.dart';
import '../models/gamification_result.dart';
import '../services/achievement_service.dart';
import '../utils/level_utils.dart';

/// GamificationRepository — nơi duy nhất được phép cộng XP và mở khóa
/// Achievement cho user.
///
/// ⚠️ Lưu ý về giới hạn thiết kế: vì app không có backend/Cloud
/// Function riêng, việc cộng XP được thực hiện TRỰC TIẾP từ client
/// (chính user đó tự ghi XP của mình lên Firestore). Điều này có nghĩa
/// về mặt lý thuyết, 1 user có kỹ thuật đủ giỏi vẫn có thể tự sửa XP
/// của mình qua Firestore API trực tiếp (không qua giao diện app). Đây
/// là đánh đổi chấp nhận được cho 1 đồ án học thuật (không phải game
/// cạnh tranh/có tiền thật) — ghi chú rõ trong báo cáo nếu cần.
///
/// Mỗi lần cộng XP dùng 1-2 Firestore Transaction để đảm bảo tính đúng
/// đắn khi đọc-tính-ghi (level phụ thuộc vào tổng XP, không phải phép
/// cộng đơn thuần nên không dùng FieldValue.increment được).
class GamificationRepository {
  final FirebaseFirestore _firestore;
  final AchievementService _achievementService;

  GamificationRepository(this._firestore, this._achievementService);

  DocumentReference<Map<String, dynamic>> _userRef(String userId) =>
      _firestore.collection(FirestoreCollections.users).doc(userId);

  Future<GamificationResult> awardXpForObservation(
    String userId,
    String rarity,
  ) async {
    final bonus = switch (rarity) {
      ObservationRarity.uncommon => 5,
      ObservationRarity.rare => 15,
      ObservationRarity.veryRare => 30,
      _ => 0,
    };
    final xpGain = 10 + bonus;

    final stats =
        await _firestore.runTransaction<Map<String, dynamic>>((tx) async {
      final snap = await tx.get(_userRef(userId));
      final data = snap.data() ?? {};

      final currentXp = (data['xp'] as num?)?.toInt() ?? 0;
      final currentLevel = (data['level'] as num?)?.toInt() ?? 1;
      final currentObsCount = (data['observationCount'] as num?)?.toInt() ?? 0;
      final currentBestRarity =
          data['bestRarityFound'] as String? ?? ObservationRarity.common;

      final newXp = currentXp + xpGain;
      final newLevel = levelForXp(newXp);
      final newBestRarity = rarityRank(rarity) > rarityRank(currentBestRarity)
          ? rarity
          : currentBestRarity;

      tx.update(_userRef(userId), {
        'xp': newXp,
        'level': newLevel,
        'observationCount': currentObsCount + 1,
        'bestRarityFound': newBestRarity,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });

      return {
        'xp': newXp,
        'level': newLevel,
        'leveledUp': newLevel > currentLevel,
        'observationCount': currentObsCount + 1,
        'expeditionCount': (data['expeditionCount'] as num?)?.toInt() ?? 0,
        'bestRarityFound': newBestRarity,
        'totalDistanceMeters':
            (data['totalDistanceMeters'] as num?)?.toDouble() ?? 0,
        'visitCount': (data['visitCount'] as num?)?.toInt() ?? 0,
      };
    });

    return _checkAchievementsAndFinalize(userId, stats, xpGained: xpGain);
  }

  // ---------------------------------------------------------------------
  // Check-in "Đã đến"
  // ---------------------------------------------------------------------

  CollectionReference<Map<String, dynamic>> _visitsRef(String userId) =>
      _userRef(userId).collection('visits');

  /// `true` nếu [userId] đã check-in Observation này.
  Stream<bool> watchIsVisited(String userId, String observationId) {
    return _visitsRef(userId)
        .doc(observationId)
        .snapshots()
        .map((doc) => doc.exists);
  }

  /// XP nhận được khi check-in một Observation có độ hiếm [rarity].
  /// Thấp hơn XP tạo Observation vì "đến xem" dễ hơn "tự phát hiện".
  static int visitXpFor(String rarity) {
    final bonus = switch (rarity) {
      ObservationRarity.uncommon => 2,
      ObservationRarity.rare => 5,
      ObservationRarity.veryRare => 10,
      _ => 0,
    };
    return AppConstants.visitBaseXp + bonus;
  }

  /// Check-in "Đã đến" tại một Observation.
  ///
  /// Mỗi (user, observation) chỉ được tính 1 lần: document
  /// `users/{userId}/visits/{observationId}` được tạo trong CÙNG
  /// transaction với việc cộng XP nên không thể bấm 2 lần để ăn XP kép.
  ///
  /// Trả về `null` nếu user đã check-in Observation này từ trước (không
  /// cộng gì cả); ngược lại trả về kết quả gồm XP, level và các
  /// Achievement vừa mở khóa.
  Future<GamificationResult?> checkInVisit({
    required String userId,
    required String observationId,
    required String rarity,
  }) async {
    final xpGain = visitXpFor(rarity);
    final visitRef = _visitsRef(userId).doc(observationId);

    final stats =
        await _firestore.runTransaction<Map<String, dynamic>?>((tx) async {
      // Mọi lệnh đọc phải đứng trước lệnh ghi trong transaction.
      final visitSnap = await tx.get(visitRef);
      if (visitSnap.exists) return null;
      final userSnap = await tx.get(_userRef(userId));
      final data = userSnap.data() ?? {};

      final currentXp = (data['xp'] as num?)?.toInt() ?? 0;
      final currentLevel = (data['level'] as num?)?.toInt() ?? 1;
      final currentVisitCount = (data['visitCount'] as num?)?.toInt() ?? 0;

      final newXp = currentXp + xpGain;
      final newLevel = levelForXp(newXp);
      final newVisitCount = currentVisitCount + 1;
      final now = Timestamp.fromDate(DateTime.now());

      tx.set(visitRef, {
        'observationId': observationId,
        'rarity': rarity,
        'xpAwarded': xpGain,
        'visitedAt': now,
      });
      tx.update(_userRef(userId), {
        'xp': newXp,
        'level': newLevel,
        'visitCount': newVisitCount,
        'updatedAt': now,
      });

      return {
        'xp': newXp,
        'level': newLevel,
        'leveledUp': newLevel > currentLevel,
        'observationCount': (data['observationCount'] as num?)?.toInt() ?? 0,
        'expeditionCount': (data['expeditionCount'] as num?)?.toInt() ?? 0,
        'bestRarityFound':
            data['bestRarityFound'] as String? ?? ObservationRarity.common,
        'totalDistanceMeters':
            (data['totalDistanceMeters'] as num?)?.toDouble() ?? 0,
        'visitCount': newVisitCount,
      };
    });

    if (stats == null) return null;
    return _checkAchievementsAndFinalize(userId, stats, xpGained: xpGain);
  }

  /// Cộng XP "trần trụi" — không đi kèm cập nhật counter nào khác
  /// (observationCount/expeditionCount/...), không kiểm tra Achievement
  /// mới. Dùng cho các nguồn thưởng XP rời rạc như Mission reward
  /// (Phase 8) — tái sử dụng đúng logic tính Level (đọc-tính-ghi bằng
  /// Transaction) thay vì viết lại 1 bản riêng ở MissionRepository.
  /// Đối chiếu lại số liệu với dữ liệu thật: cộng bù XP cho bài đăng /
  /// check-in chưa được tính, rồi mở khóa Achievement còn thiếu.
  /// Gọi nhiều lần vẫn an toàn (chỉ bù phần chênh lệch).
  Future<GamificationResult> syncProgress(String userId) async {
    final posts = await _firestore
        .collection(FirestoreCollections.observations)
        .where('creatorId', isEqualTo: userId)
        .get();
    final visits = await _visitsRef(userId).get();

    var bestPosted = ObservationRarity.common;
    for (final doc in posts.docs) {
      final rarity = doc.data()['rarity'] as String? ?? bestPosted;
      if (rarityRank(rarity) > rarityRank(bestPosted)) bestPosted = rarity;
    }

    var gained = 0;
    final stats =
        await _firestore.runTransaction<Map<String, dynamic>>((tx) async {
      final snap = await tx.get(_userRef(userId));
      final data = snap.data() ?? {};
      int read(String key) => (data[key] as num?)?.toInt() ?? 0;

      final oldPosts = read('observationCount');
      final oldVisits = read('visitCount');
      final missingPosts = max(0, posts.docs.length - oldPosts);
      final missingVisits = max(0, visits.docs.length - oldVisits);
      // Bù mức XP cơ bản (không tính thưởng độ hiếm).
      gained = missingPosts * 10 + missingVisits * AppConstants.visitBaseXp;

      final oldBest =
          data['bestRarityFound'] as String? ?? ObservationRarity.common;
      final best =
          rarityRank(bestPosted) > rarityRank(oldBest) ? bestPosted : oldBest;
      final xp = read('xp') + gained;
      final level = levelForXp(xp);
      final postCount = oldPosts + missingPosts;
      final visitCount = oldVisits + missingVisits;

      tx.update(_userRef(userId), {
        'xp': xp,
        'level': level,
        'observationCount': postCount,
        'visitCount': visitCount,
        'bestRarityFound': best,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });

      return {
        'xp': xp,
        'level': level,
        'leveledUp': level > max(1, read('level')),
        'observationCount': postCount,
        'expeditionCount': read('expeditionCount'),
        'bestRarityFound': best,
        'totalDistanceMeters':
            (data['totalDistanceMeters'] as num?)?.toDouble() ?? 0.0,
        'visitCount': visitCount,
      };
    });

    return _checkAchievementsAndFinalize(userId, stats, xpGained: gained);
  }

  Future<GamificationResult> awardBonusXp(String userId, int amount) async {
    final result =
        await _firestore.runTransaction<Map<String, dynamic>>((tx) async {
      final snap = await tx.get(_userRef(userId));
      final data = snap.data() ?? {};
      final currentXp = (data['xp'] as num?)?.toInt() ?? 0;
      final currentLevel = (data['level'] as num?)?.toInt() ?? 1;

      final newXp = currentXp + amount;
      final newLevel = levelForXp(newXp);

      tx.update(_userRef(userId), {
        'xp': newXp,
        'level': newLevel,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });

      return {
        'xp': newXp,
        'level': newLevel,
        'leveledUp': newLevel > currentLevel,
      };
    });

    return GamificationResult(
      xp: result['xp'] as int,
      level: result['level'] as int,
      leveledUp: result['leveledUp'] as bool,
    );
  }

  /// Sau khi cộng XP cơ bản (từ Observation), kiểm tra xem
  /// chỉ số mới có vừa đủ mở khóa Achievement nào chưa từng có không.
  /// Nếu có, cộng thêm XP thưởng từ Achievement đó bằng 1 transaction
  /// thứ hai (tách riêng để logic mỗi transaction đơn giản, dễ kiểm
  /// soát đúng-sai, thay vì gộp tất cả vào 1 transaction phức tạp).
  Future<GamificationResult> _checkAchievementsAndFinalize(
    String userId,
    Map<String, dynamic> stats, {
    int xpGained = 0,
  }) async {
    final baseResult = GamificationResult(
      xp: stats['xp'] as int,
      level: stats['level'] as int,
      leveledUp: stats['leveledUp'] as bool,
      xpGained: xpGained,
    );

    final achievements = await _achievementService.getAchievementsOnce();
    if (achievements.isEmpty) return baseResult;

    final userSnap = await _userRef(userId).get();
    final unlockedIds = List<String>.from(
      (userSnap.data()?['unlockedAchievementIds'] as List?) ?? [],
    );

    final newlyUnlocked = <AchievementModel>[];
    for (final achievement in achievements) {
      if (unlockedIds.contains(achievement.id)) continue;
      final met = achievement.isMetBy(
        observationCount: stats['observationCount'] as int,
        expeditionCount: stats['expeditionCount'] as int,
        bestRarityFound: stats['bestRarityFound'] as String,
        totalDistanceMeters: stats['totalDistanceMeters'] as double,
        visitCount: (stats['visitCount'] as int?) ?? 0,
      );
      if (met) newlyUnlocked.add(achievement);
    }

    if (newlyUnlocked.isEmpty) return baseResult;

    final bonusXp = newlyUnlocked.fold<int>(0, (sum, a) => sum + a.xpReward);
    final newIds = [...unlockedIds, ...newlyUnlocked.map((a) => a.id)];

    final finalResult =
        await _firestore.runTransaction<Map<String, dynamic>>((tx) async {
      final snap = await tx.get(_userRef(userId));
      final data = snap.data() ?? {};
      final currentXp = (data['xp'] as num?)?.toInt() ?? 0;
      final currentLevel = (data['level'] as num?)?.toInt() ?? 1;

      final newXp = currentXp + bonusXp;
      final newLevel = levelForXp(newXp);

      tx.update(_userRef(userId), {
        'xp': newXp,
        'level': newLevel,
        'unlockedAchievementIds': newIds,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });

      return {
        'xp': newXp,
        'level': newLevel,
        'leveledUp': newLevel > currentLevel,
      };
    });

    return GamificationResult(
      xp: finalResult['xp'] as int,
      level: finalResult['level'] as int,
      leveledUp: (finalResult['leveledUp'] as bool) || baseResult.leveledUp,
      newlyUnlocked: newlyUnlocked,
      xpGained: xpGained + bonusXp,
    );
  }
}

final gamificationRepositoryProvider = Provider<GamificationRepository>((ref) {
  final firestore = ref.watch(firestoreProvider);
  final achievementService = ref.watch(achievementServiceProvider);
  return GamificationRepository(firestore, achievementService);
});
