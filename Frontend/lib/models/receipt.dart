class Receipt {
  const Receipt({
    required this.id,
    required this.imageUrl,
    required this.createdAt,
    this.imagePath,
    this.expenseId = '',
  });

  final int id;
  final String imageUrl;
  final DateTime createdAt;

  /// Đường dẫn ảnh có kiểm tra quyền qua gateway, ví dụ `/api/receipts/5/image/` (cần JWT).
  final String? imagePath;

  /// Id khoản chi (document Firestore) mà ảnh được gắn vào; rỗng nếu là ảnh chụp rời.
  final String expenseId;

  factory Receipt.fromJson(Map<String, dynamic> json) {
    return Receipt(
      id: json['id'] as int,
      imageUrl: json['image'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      imagePath: json['image_path'] as String?,
      expenseId: json['expense_id'] as String? ?? '',
    );
  }

  Receipt copyWith({String? imageUrl}) => Receipt(
    id: id,
    imageUrl: imageUrl ?? this.imageUrl,
    createdAt: createdAt,
    imagePath: imagePath,
    expenseId: expenseId,
  );
}
