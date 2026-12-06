import json
import logging

from django.http import FileResponse, Http404
from django.utils import timezone
from rest_framework import mixins, viewsets
from rest_framework.decorators import action
from rest_framework.parsers import FormParser, MultiPartParser
from rest_framework.renderers import BaseRenderer, JSONRenderer
from rest_framework.response import Response

from receipts.models import Receipt
from receipts.serializers import ReceiptSerializer, ReceiptStatsSerializer

logger = logging.getLogger(__name__)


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
