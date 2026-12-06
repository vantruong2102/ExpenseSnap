import 'package:flutter/painting.dart';

/// 8 loại danh mục khoản chi mà ExpenseService chấp nhận (`category_type`), theo thứ tự cố định.
///
/// Lưu ý: tiêu chí US-19 trên Jira ghi 7 loại ("Di chuyển", "Sức khỏe", không có "Giáo dục");
/// code hiện tại dùng 8 loại dưới đây.
class ExpenseCategories {
  ExpenseCategories._();

  static const String other = 'Khác';

  static const List<String> all = ['Ăn uống', 'Đi lại', 'Mua sắm', 'Hóa đơn', 'Giải trí', 'Y tế', 'Giáo dục', other];

  /// Màu biểu đồ cho từng danh mục, cố định theo danh mục (không theo thứ hạng).
  ///
  /// Giữ họ màu của `_categoryStyle` ở Trang chủ / Chi tiết khoản chi, nhưng chỉnh độ sáng/độ đậm để 8 màu
  /// phân biệt được với nhau ở mọi cặp (kể cả người mù màu đỏ-lục), vì lát cạnh nhau thay đổi theo số tiền.
  /// Đã kiểm tra trên nền #FFFDF9: ΔE (OKLab×100) thấp nhất 15,4 với mắt thường, 8,2 khi mô phỏng mù màu.
  /// Vài màu sáng có tương phản < 3:1 với nền, nên biểu đồ luôn kèm chú thích có tên danh mục.
  static const Map<String, Color> chartColors = {
    'Ăn uống': Color(0xFFD36020), // cam
    'Đi lại': Color(0xFF43AFEA), // xanh dương
    'Mua sắm': Color(0xFFF57BBA), // hồng
    'Hóa đơn': Color(0xFFDCAF45), // vàng mù tạt
    'Giải trí': Color(0xFFA03237), // đỏ đậm
    'Y tế': Color(0xFF41AE76), // xanh lá
    'Giáo dục': Color(0xFFA666EB), // tím
    other: Color(0xFF7A736B), // xám trung tính cho "Khác"
  };

  /// Loại danh mục để thống kê: loại không nằm trong 8 loại (rỗng, dữ liệu cũ) được tính vào "Khác".
  static String normalize(String categoryType) {
    final type = categoryType.trim();
    return all.contains(type) ? type : other;
  }

  static Color colorOf(String categoryType) => chartColors[normalize(categoryType)]!;
}
