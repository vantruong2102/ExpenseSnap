from django.core.validators import RegexValidator
from django.urls import reverse
from rest_framework import serializers

from receipts.models import Receipt

MAX_RECEIPT_SIZE_MB = 10


class ReceiptSerializer(serializers.ModelSerializer):
    expense_id = serializers.CharField(
        max_length=128,
        required=False,
        allow_blank=True,
        validators=[RegexValidator(r'^[A-Za-z0-9_-]+$', 'Mã khoản chi không hợp lệ.')],
    )
    # Đường dẫn ảnh có kiểm tra quyền (cần JWT), tương đối với API Gateway
    image_path = serializers.SerializerMethodField()

    class Meta:
        model = Receipt
        fields = ['id', 'image', 'image_path', 'expense_id', 'created_at']
        read_only_fields = ['id', 'created_at']

    def get_image_path(self, receipt):
        return reverse('receipt-image', args=[receipt.pk])

    def validate_image(self, value):
        if value.size > MAX_RECEIPT_SIZE_MB * 1024 * 1024:
            raise serializers.ValidationError(f'Ảnh hóa đơn không được vượt quá {MAX_RECEIPT_SIZE_MB}MB.')
        return value


class ReceiptStatsSerializer(serializers.Serializer):
    total = serializers.IntegerField()
    today = serializers.IntegerField()
