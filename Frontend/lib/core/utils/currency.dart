final RegExp _thousands = RegExp(r'\B(?=(\d{3})+(?!\d))');

/// Định dạng số tiền VNĐ: `1250000` → `1.250.000 ₫`. Làm tròn về đồng; giá trị không hợp lệ (NaN, vô cực) hiển thị `0 ₫`.
String formatVnd(num amount) {
  if (!amount.isFinite) return '0 ₫';
  final rounded = amount.round();
  final digits = rounded.abs().toString().replaceAllMapped(_thousands, (_) => '.');
  return '${rounded < 0 ? '-' : ''}$digits ₫';
}
