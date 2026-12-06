import json
import logging
from datetime import timedelta

from django.http import FileResponse, Http404
from django.utils import timezone
from drf_spectacular.utils import extend_schema
from rest_framework import mixins, viewsets
from rest_framework.decorators import action
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.renderers import BaseRenderer, JSONRenderer
from rest_framework.response import Response

from receipts.models import Receipt
from receipts.serializers import (
    ReceiptSerializer,
    ReceiptStatsSerializer,
    ReconcileResultSerializer,
    ReconcileSerializer,
)

logger = logging.getLogger(__name__)

# Ảnh vừa tải lên có thể chưa kịp gắn vào khoản chi trên Firestore: không coi là mồ côi trong khoảng này
ORPHAN_GRACE_PERIOD = timedelta(minutes=10)


class AnyMediaRenderer(BaseRenderer):
    """Cho phép client gửi Accept: image/* (ví dụ trình duyệt, Image.network) mà không bị 406.

    Ảnh trả về bằng FileResponse nên không đi qua renderer; renderer này chỉ dùng khi phải trả lỗi.
    """

    media_type = '*/*'
    format = None
    charset = None

    def render(self, data, accepted_media_type=None, renderer_context=None):
        if isinstance(data, (bytes, str)):
            return data
        return json.dumps(data, ensure_ascii=False).encode()


class ReceiptViewSet(
    mixins.CreateModelMixin,
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    mixins.DestroyModelMixin,
    viewsets.GenericViewSet,
):
    serializer_class = ReceiptSerializer
    parser_classes = [MultiPartParser, FormParser]

    def get_queryset(self):
        return Receipt.objects.filter(user_id=self.request.user.id)

    def perform_create(self, serializer):
        serializer.save(user_id=self.request.user.id)

    def perform_destroy(self, instance):
        instance.image.delete(save=False)
        instance.delete()

    @action(detail=False, methods=['get'], serializer_class=ReceiptStatsSerializer)
    def stats(self, request):
        receipts = self.get_queryset()
        data = {
            'total': receipts.count(),
            'today': receipts.filter(created_at__date=timezone.localdate()).count(),
        }
        return Response(ReceiptStatsSerializer(data).data)

    @action(detail=True, methods=['get'], renderer_classes=[JSONRenderer, AnyMediaRenderer])
    def image(self, request, pk=None):
        """Trả file ảnh hóa đơn; chỉ chủ sở hữu xem được (ảnh của người khác: 404, không token: 401)."""
        receipt = self.get_object()
        try:
            file = receipt.image.open('rb')
        except (FileNotFoundError, ValueError):
            logger.warning('Receipt #%s has no image file on disk: %s', receipt.pk, receipt.image.name)
            raise Http404('Không tìm thấy ảnh hóa đơn.')
        response = FileResponse(file)
        response['Cache-Control'] = 'private, max-age=3600'
        return response

    @extend_schema(request=ReconcileSerializer, responses=ReconcileResultSerializer)
    @action(detail=False, methods=['post'], parser_classes=[JSONParser], serializer_class=ReconcileSerializer)
    def reconcile(self, request):
        """US-17 (EX-33): dọn ảnh mồ côi của người dùng (bản ghi + file).

        Client gửi danh sách id khoản chi còn tồn tại. Hóa đơn bị xóa khi: thuộc người dùng, có expense_id,
        expense_id không còn trong danh sách và đã tạo quá ORPHAN_GRACE_PERIOD. Ảnh chụp rời (không có
        expense_id) và hóa đơn của người khác không bị đụng tới.
        """
        serializer = ReconcileSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        existing = set(serializer.validated_data['expense_ids'])
        cutoff = timezone.now() - ORPHAN_GRACE_PERIOD

        deleted = 0
        for receipt in self.get_queryset().exclude(expense_id='').filter(created_at__lt=cutoff):
            if receipt.expense_id in existing:
                continue
            logger.info(
                'Reconcile: delete orphan receipt #%s (user %s, expense %s)',
                receipt.pk, receipt.user_id, receipt.expense_id,
            )
            self.perform_destroy(receipt)
            deleted += 1
        return Response(ReconcileResultSerializer({'deleted': deleted}).data)
