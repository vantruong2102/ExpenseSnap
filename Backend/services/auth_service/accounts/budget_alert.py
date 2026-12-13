import logging
from decimal import Decimal
from email.utils import formataddr

from django.conf import settings
from django.core.mail import send_mail
from rest_framework import serializers, status
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

logger = logging.getLogger(__name__)


class BudgetExceededAlertSerializer(serializers.Serializer):
    monthly_limit = serializers.DecimalField(max_digits=14, decimal_places=2, min_value=Decimal('0.01'))
    current_total = serializers.DecimalField(max_digits=14, decimal_places=2, min_value=Decimal('0'))
    attempted_amount = serializers.DecimalField(max_digits=14, decimal_places=2, min_value=Decimal('0.01'))
    month = serializers.RegexField(r'^\d{4}-(0[1-9]|1[0-2])$')


def _format_vnd(amount):
    return f'{int(amount):,}'.replace(',', '.') + ' đ'


class BudgetExceededAlertView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request):
        serializer = BudgetExceededAlertSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = (request.user.email or '').strip()
        if not email:
            return Response({'detail': 'Tài khoản chưa có email nhận cảnh báo.'}, status=status.HTTP_400_BAD_REQUEST)

        data = serializer.validated_data
        if not settings.EMAIL_HOST_USER or not settings.EMAIL_HOST_PASSWORD or not settings.DEFAULT_FROM_EMAIL:
            logger.error('Monthly budget alert SMTP configuration is incomplete.')
            return Response(
                {'detail': 'Cấu hình Gmail SMTP chưa đầy đủ trong Backend/.env.'},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        subject = f'Cảnh báo vượt hạn mức chi tiêu ExpenseSnap - {data["month"]}'
        body = (
            f'Xin chào {request.user.first_name or "bạn"},\n\n'
            f'Tổng chi tháng {data["month"]} hiện tại: {_format_vnd(data["current_total"])}.\n'
            f'Khoản chi bạn vừa nhập: {_format_vnd(data["attempted_amount"])}.\n'
            f'Hạn mức tháng: {_format_vnd(data["monthly_limit"])}.\n\n'
            'Khoản chi mới sẽ vượt hạn mức nên ExpenseSnap đã không lưu khoản chi đó. '
            'Hãy kiểm tra lại các khoản chi hoặc điều chỉnh hạn mức trong ứng dụng.'
        )
        try:
            sent_count = send_mail(
                subject,
                body,
                formataddr((settings.EMAIL_DISPLAY_NAME, settings.DEFAULT_FROM_EMAIL)),
                [email],
                fail_silently=False,
            )
            if sent_count != 1:
                logger.error('SMTP backend did not confirm sending a budget alert for user %s.', request.user.pk)
                return Response(
                    {'detail': 'Máy chủ chưa xác nhận gửi được email cảnh báo.'},
                    status=status.HTTP_503_SERVICE_UNAVAILABLE,
                )
        except Exception:
            logger.exception('Failed to send monthly budget alert for user %s.', request.user.pk)
            return Response(
                {'detail': 'Không gửi được email cảnh báo. Kiểm tra cấu hình Gmail SMTP ở Backend/.env.'},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )
        return Response({'sent': True, 'recipient': email}, status=status.HTTP_200_OK)
