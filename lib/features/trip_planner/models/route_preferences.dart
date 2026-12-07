/// Phương tiện di chuyển khi khám phá. Quyết định tốc độ di chuyển gửi
/// cho AI, thời gian "mất thêm" mỗi điểm dừng (gửi xe/đỗ xe) và kiểu
/// chỉ đường mở trên Google Maps.
///
/// Các con số là ƯỚC LƯỢNG cho đường phố nội đô (đã gồm kẹt xe, đèn đỏ,
/// vì khoảng cách bên server là chim bay × 1.3). Muốn chỉnh cho sát thực
/// tế thành phố của bạn thì chỉ cần sửa tại đây.
enum TransportMode {
  walk(
    label: 'Đi bộ',
    speedKmh: 4.5,
    parkingMinutes: 0,
    googleTravelMode: 'walking',
    legLabel: 'đi bộ',
  ),
  motorbike(
    label: 'Xe máy',
    speedKmh: 25,
    parkingMinutes: 2,
    googleTravelMode: 'two-wheeler',
    legLabel: 'đi xe máy',
  ),
  car(
    label: 'Ô tô',
    speedKmh: 28,
    parkingMinutes: 5,
    googleTravelMode: 'driving',
    legLabel: 'đi ô tô',
  );

  const TransportMode({
    required this.label,
    required this.speedKmh,
    required this.parkingMinutes,
    required this.googleTravelMode,
    required this.legLabel,
  });

  /// Tên hiển thị trên nút chọn.
  final String label;

  /// Tốc độ di chuyển trung bình (km/h).
  final double speedKmh;

  /// Phút cộng thêm cho MỖI điểm dừng (tìm chỗ gửi xe/đỗ xe, lấy xe...).
  final int parkingMinutes;

  /// Giá trị `travelmode` của Google Maps URL API.
  final String googleTravelMode;

  /// Cụm động từ dùng trong câu: "~5 phút đi xe máy".
  final String legLabel;

  /// "~5 km/h", "~25 km/h".
  String get speedLabel =>
      '~${speedKmh.toStringAsFixed(speedKmh % 1 == 0 ? 0 : 1)} km/h';
}

enum RarityPreference {
  any('Không quan trọng', 'any'),
  rare('Ưu tiên hiếm', 'rare'),
  common('Ưu tiên phổ biến', 'common');

  const RarityPreference(this.label, this.wireValue);

  final String label;
  final String wireValue;
}

/// Giới hạn của thanh trượt/ô nhập. Server (ai_route_server/app/schemas.py)
/// cho phép rộng hơn: thời gian 10–720 phút, 1–12 điểm dừng, 30 thẻ.
const int kMinTimeBudgetMinutes = 30;
const int kMaxTimeBudgetMinutes = 360;
const int kTimeBudgetStepMinutes = 15;
const int kMinStops = 1;
const int kMaxStops = 10;
const int kMaxRouteTags = 10;

/// Toàn bộ yêu cầu người dùng nhập ở form lập lộ trình.
class RoutePreferences {
  /// Tổng thời gian (di chuyển + dừng), phút.
  final int timeBudgetMinutes;

  /// Danh mục yêu thích. Rỗng = để AI tự suy ra từ lịch sử.
  final Set<String> categoryIds;

  /// Thẻ người dùng tự nhập (đã chuẩn hóa: chữ thường, '_' thay khoảng trắng).
  final Set<String> tags;

  final RarityPreference rarity;

  /// Phương tiện di chuyển.
  final TransportMode transport;

  /// Số điểm dừng tối đa (kMinStops..kMaxStops).
  final int maxStops;

  /// true = quay về điểm xuất phát; false = kết thúc ở điểm dừng cuối.
  final bool roundTrip;

  /// Ưu tiên chỗ người dùng chưa ghi nhận.
  final bool preferNewPlaces;

  const RoutePreferences({
    this.timeBudgetMinutes = 60,
    this.categoryIds = const <String>{},
    this.tags = const <String>{},
    this.rarity = RarityPreference.any,
    this.transport = TransportMode.walk,
    this.maxStops = 6,
    this.roundTrip = true,
    this.preferNewPlaces = true,
  });

  RoutePreferences copyWith({
    int? timeBudgetMinutes,
    Set<String>? categoryIds,
    Set<String>? tags,
    RarityPreference? rarity,
    TransportMode? transport,
    int? maxStops,
    bool? roundTrip,
    bool? preferNewPlaces,
  }) {
    return RoutePreferences(
      timeBudgetMinutes: timeBudgetMinutes ?? this.timeBudgetMinutes,
      categoryIds: categoryIds ?? this.categoryIds,
      tags: tags ?? this.tags,
      rarity: rarity ?? this.rarity,
      transport: transport ?? this.transport,
      maxStops: maxStops ?? this.maxStops,
      roundTrip: roundTrip ?? this.roundTrip,
      preferNewPlaces: preferNewPlaces ?? this.preferNewPlaces,
    );
  }
}
