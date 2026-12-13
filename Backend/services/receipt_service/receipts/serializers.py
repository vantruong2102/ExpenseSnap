from django.core.validators import RegexValidator
from django.urls import reverse
from PIL import Image, UnidentifiedImageError
from rest_framework import serializers

from receipts.models import Receipt

MAX_RECEIPT_SIZE_MB = 10
MAX_RECONCILE_EXPENSE_IDS = 5000

expense_id_validator = RegexValidator(r'^[A-Za-z0-9_-]+$', 'Mã khoản chi không hợp lệ.')


class ReceiptSerializer(serializers.ModelSerializer):
    expense_id = serializers.CharField(
        max_length=128,
        required=False,
        allow_blank=True,
        validators=[expense_id_validator],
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

        image_format = None
        try:
            value.seek(0)
            with Image.open(value) as image:
                image_format = image.format
                image.verify()
        except (UnidentifiedImageError, OSError, ValueError):
            raise serializers.ValidationError('Chỉ hỗ trợ ảnh JPG/JPEG hoặc PNG.')
        finally:
            value.seek(0)

        if image_format not in {'JPEG', 'PNG'}:
            raise serializers.ValidationError('Chỉ hỗ trợ ảnh JPG/JPEG hoặc PNG.')
        return value


class ReceiptStatsSerializer(serializers.Serializer):
    total = serializers.IntegerField()
    today = serializers.IntegerField()


class ReconcileSerializer(serializers.Serializer):
    """US-17 (EX-33): danh sách id khoản chi còn tồn tại trên Firestore của người dùng."""

    expense_ids = serializers.ListField(
        child=serializers.CharField(max_length=128, validators=[expense_id_validator]),
        allow_empty=True,
        max_length=MAX_RECONCILE_EXPENSE_IDS,
    )


class ReconcileResultSerializer(serializers.Serializer):
    deleted = serializers.IntegerField()
