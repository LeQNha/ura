/// Một cặp tọa độ (độ thập phân).
class GeoCoordinate {
  final double latitude;
  final double longitude;

  const GeoCoordinate(this.latitude, this.longitude);

  /// "16.816300, 107.100300"
  String get label =>
      '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
}

final _numberPattern = RegExp(r'[-+]?\d+(?:[.,]\d+)?');
final _separatorPattern = RegExp(r'[\s,;°()]');

/// Đọc tọa độ dạng độ thập phân từ chuỗi người dùng nhập/dán, ví dụ:
///   16.8163, 107.1003      (kiểu copy từ Google Maps)
///   16.8163 107.1003
///   16,8163; 107,1003      (dấu phẩy thập phân kiểu Việt Nam)
///   (16.8163, 107.1003)
///
/// Trả về `null` nếu chuỗi KHÔNG phải tọa độ — để nơi gọi coi đó là tên
/// địa điểm bình thường. Cố ý khắt khe để không "cướp" các chuỗi địa chỉ:
///   - đúng 2 số, và cả 2 đều có phần thập phân (số nhà "16 107" không
///     bị nhầm là tọa độ);
///   - ngoài 2 số chỉ được có dấu phân cách (khoảng trắng , ; ° ngoặc);
///   - vĩ độ trong [-90, 90], kinh độ trong [-180, 180].
///
/// Nếu người dùng gõ ngược thứ tự (kinh độ trước, vd "107.1003, 16.8163")
/// thì tự đảo lại khi chỉ có cách đảo mới hợp lệ.
GeoCoordinate? parseCoordinates(String input) {
  final text = input.trim();
  if (text.isEmpty) return null;

  final matches = _numberPattern.allMatches(text).toList();
  if (matches.length != 2) return null;

  final leftover = text.replaceAll(_numberPattern, '');
  if (leftover.replaceAll(_separatorPattern, '').isNotEmpty) return null;

  final rawA = matches[0].group(0)!;
  final rawB = matches[1].group(0)!;
  final hasFractionA = rawA.contains('.') || rawA.contains(',');
  final hasFractionB = rawB.contains('.') || rawB.contains(',');
  if (!hasFractionA || !hasFractionB) return null;

  var a = double.tryParse(rawA.replaceAll(',', '.'));
  var b = double.tryParse(rawB.replaceAll(',', '.'));
  if (a == null || b == null) return null;

  // Gõ ngược (kinh độ, vĩ độ): chỉ đảo khi vị trí đầu rõ ràng không thể
  // là vĩ độ nhưng đảo lại thì hợp lệ.
  if (a.abs() > 90 && b.abs() <= 90) {
    final tmp = a;
    a = b;
    b = tmp;
  }

  if (a.abs() > 90 || b.abs() > 180) return null;
  return GeoCoordinate(a, b);
}
