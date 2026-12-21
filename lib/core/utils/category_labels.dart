/// Việt hóa tên danh mục (Category) để hiển thị trên giao diện.
///
/// Vì sao cần file này: các danh mục mặc định từng được seed vào
/// Firestore bằng tiếng Anh ('Architecture', 'Abandoned'...) nên giao
/// diện tiếng Việt vẫn hiện chữ Anh. Thay vì sửa dữ liệu trên Firestore
/// hoặc sửa từng màn hình, ta dịch MỘT LẦN ở lúc đọc dữ liệu
/// (CategoryModel.fromMap và ObservationModel.fromMap gọi hàm này), nên
/// mọi màn hình dùng `categoryName` / `category.name` đều tự hiện tiếng
/// Việt.
///
/// - Tên đã là tiếng Việt (hoặc do Admin tự đặt tên mới) → giữ nguyên.
/// - Chỉ dịch các tên mặc định có trong bảng dưới đây.
/// - Muốn thêm danh mục mặc định mới: thêm 1 dòng vào [_viByEnglishName].
library;

/// Khóa: tên tiếng Anh viết thường, bỏ khoảng trắng quanh dấu '/'.
const Map<String, String> _viByEnglishName = {
  // Bộ danh mục đang dùng trên Firestore
  'architecture': 'Kiến trúc',
  'forgotten place': 'Nơi bị lãng quên',
  'urban trace': 'Dấu vết đô thị',
  'infrastructure': 'Hạ tầng',
  'cultural & historical': 'Văn hóa & Lịch sử',
  'street art': 'Nghệ thuật đường phố',
  'local life': 'Đời sống địa phương',
  'hidden nature': 'Thiên nhiên ẩn mình',
  'scenic & atmospheric': 'Cảnh quan & Không khí',
  'interesting place': 'Nơi thú vị',
  'other': 'Khác',
  // Bộ danh mục seed cũ (phòng khi còn bài đăng cũ mang các tên này)
  'sign/advertisement': 'Biển hiệu / Quảng cáo',
  'commercial trace': 'Dấu vết thương mại',
  'urban structure': 'Cấu trúc đô thị',
  'abandoned': 'Bỏ hoang',
  'door/window': 'Cửa / Cửa sổ',
};

String localizeCategoryName(String name) {
  final key = name
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s*/\s*'), '/')
      .replaceAll(RegExp(r'\s+and\s+'), ' & ')
      .replaceAll(RegExp(r'\s*&\s*'), ' & ')
      .replaceAll(RegExp(r'\s+'), ' ');
  return _viByEnglishName[key] ?? name;
}
