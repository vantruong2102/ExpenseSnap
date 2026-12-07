import io
import shutil
import tempfile
from datetime import timedelta

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import override_settings
from django.urls import reverse
from django.utils import timezone
from PIL import Image
from rest_framework import status
from rest_framework.test import APITestCase
from rest_framework_simplejwt.tokens import AccessToken

from receipts.models import Receipt

TEMP_MEDIA_ROOT = tempfile.mkdtemp()
USER_ID = 1
OTHER_USER_ID = 2


def make_image_file(name='receipt.jpg'):
    buffer = io.BytesIO()
    Image.new('RGB', (20, 20), color='white').save(buffer, format='JPEG')
    return SimpleUploadedFile(name, buffer.getvalue(), content_type='image/jpeg')


def make_access_token(user_id):
    """Token giống hệt token do auth-service phát hành (cùng khóa ký), không cần gọi auth-service."""
    token = AccessToken()
    token['user_id'] = user_id
    return str(token)


@override_settings(MEDIA_ROOT=TEMP_MEDIA_ROOT)
class ReceiptApiTests(APITestCase):
    list_url = reverse('receipt-list')

    @classmethod
    def tearDownClass(cls):
        super().tearDownClass()
        shutil.rmtree(TEMP_MEDIA_ROOT, ignore_errors=True)

    def authenticate(self, user_id=USER_ID):
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {make_access_token(user_id)}')

    def test_upload_requires_authentication(self):
        response = self.client.post(self.list_url, {'image': make_image_file()}, format='multipart')

        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)

    def test_rejects_token_with_invalid_signature(self):
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {make_access_token(USER_ID)}tampered')

        self.assertEqual(self.client.get(self.list_url).status_code, status.HTTP_401_UNAUTHORIZED)

    def test_upload_receipt_image(self):
        self.authenticate()
        response = self.client.post(self.list_url, {'image': make_image_file()}, format='multipart')

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        receipt = Receipt.objects.get(pk=response.data['id'])
        self.assertEqual(receipt.user_id, USER_ID)
        self.assertTrue(receipt.image.name.startswith(f'receipts/{USER_ID}/'))
        self.assertTrue(response.data['image'].startswith('http'))

    def test_image_url_uses_gateway_host(self):
        self.authenticate()
        response = self.client.post(
            self.list_url, {'image': make_image_file()}, format='multipart', HTTP_X_FORWARDED_HOST='localhost:8000'
        )

        self.assertTrue(response.data['image'].startswith('http://localhost:8000/media/'))

    def test_upload_rejects_non_image_file(self):
        self.authenticate()
        fake = SimpleUploadedFile('receipt.jpg', b'not an image', content_type='image/jpeg')
        response = self.client.post(self.list_url, {'image': fake}, format='multipart')

        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('image', response.data)

    def test_upload_rejects_missing_image(self):
        self.authenticate()
        response = self.client.post(self.list_url, {}, format='multipart')

        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_list_only_returns_own_receipts(self):
        Receipt.objects.create(user_id=USER_ID, image=make_image_file())
        Receipt.objects.create(user_id=OTHER_USER_ID, image=make_image_file())
        self.authenticate()

        response = self.client.get(self.list_url)

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data), 1)

    def test_cannot_delete_other_users_receipt(self):
        receipt = Receipt.objects.create(user_id=OTHER_USER_ID, image=make_image_file())
        self.authenticate()

        response = self.client.delete(reverse('receipt-detail', args=[receipt.pk]))

        self.assertEqual(response.status_code, status.HTTP_404_NOT_FOUND)
        self.assertTrue(Receipt.objects.filter(pk=receipt.pk).exists())

    def test_stats_counts_own_receipts(self):
        Receipt.objects.create(user_id=USER_ID, image=make_image_file())
        Receipt.objects.create(user_id=USER_ID, image=make_image_file())
        Receipt.objects.create(user_id=OTHER_USER_ID, image=make_image_file())
        self.authenticate()

        response = self.client.get(reverse('receipt-stats'))

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data, {'total': 2, 'today': 2})


@override_settings(MEDIA_ROOT=TEMP_MEDIA_ROOT)
class ReceiptExpenseLinkTests(APITestCase):
    """US-16 (EX-32): ảnh hóa đơn gắn với khoản chi và chỉ chủ sở hữu xem được."""

    list_url = reverse('receipt-list')

    def authenticate(self, user_id=USER_ID):
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {make_access_token(user_id)}')

    def upload(self, **extra):
        return self.client.post(self.list_url, {'image': make_image_file(), **extra}, format='multipart')

    def test_upload_with_expense_id_links_receipt(self):
        self.authenticate()
        response = self.upload(expense_id='AbC123_x-9')

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data['expense_id'], 'AbC123_x-9')
        self.assertEqual(Receipt.objects.get(pk=response.data['id']).expense_id, 'AbC123_x-9')

    def test_upload_without_expense_id_is_still_allowed(self):
        self.authenticate()
        response = self.upload()

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data['expense_id'], '')

    def test_upload_rejects_invalid_expense_id(self):
        self.authenticate()
        for bad_id in ['../etc/passwd', 'có dấu', 'x' * 129]:
            response = self.upload(expense_id=bad_id)
            self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST, bad_id)
            self.assertIn('expense_id', response.data)
        self.assertFalse(Receipt.objects.exists())

    def test_upload_returns_protected_image_path(self):
        self.authenticate()
        response = self.upload(expense_id='exp1')

        self.assertEqual(response.data['image_path'], f'/api/receipts/{response.data["id"]}/image/')

    def test_owner_can_view_image(self):
        self.authenticate()
        receipt_id = self.upload(expense_id='exp1').data['id']

        response = self.client.get(reverse('receipt-image', args=[receipt_id]), HTTP_ACCEPT='image/*')

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response['Content-Type'], 'image/jpeg')
        body = b''.join(response.streaming_content)
        self.assertEqual(body[:2], b'\xff\xd8')  # JPEG

    def test_image_of_other_user_returns_404(self):
        receipt = Receipt.objects.create(user_id=OTHER_USER_ID, image=make_image_file(), expense_id='exp1')
        self.authenticate()

        response = self.client.get(reverse('receipt-image', args=[receipt.pk]), HTTP_ACCEPT='image/*')

        self.assertEqual(response.status_code, status.HTTP_404_NOT_FOUND)

    def test_image_requires_authentication(self):
        receipt = Receipt.objects.create(user_id=USER_ID, image=make_image_file())

        response = self.client.get(reverse('receipt-image', args=[receipt.pk]))

        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)

    def test_image_with_missing_file_returns_404(self):
        receipt = Receipt.objects.create(user_id=USER_ID, image=make_image_file())
        receipt.image.delete(save=False)
        self.authenticate()

        response = self.client.get(reverse('receipt-image', args=[receipt.pk]))

        self.assertEqual(response.status_code, status.HTTP_404_NOT_FOUND)

    def test_owner_can_delete_receipt_and_file(self):
        self.authenticate()
        receipt_id = self.upload(expense_id='exp1').data['id']
        storage = Receipt.objects.get(pk=receipt_id).image.storage
        name = Receipt.objects.get(pk=receipt_id).image.name

        response = self.client.delete(reverse('receipt-detail', args=[receipt_id]))

        self.assertEqual(response.status_code, status.HTTP_204_NO_CONTENT)
        self.assertFalse(Receipt.objects.filter(pk=receipt_id).exists())
        self.assertFalse(storage.exists(name))



@override_settings(MEDIA_ROOT=TEMP_MEDIA_ROOT)
class ReceiptReconcileTests(APITestCase):
    """US-17 (EX-33): dọn ảnh hóa đơn mồ côi (khoản chi đã bị xóa) – bản ghi và file."""

    url = reverse('receipt-reconcile')

    def authenticate(self, user_id=USER_ID):
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {make_access_token(user_id)}')

    def make_receipt(self, user_id=USER_ID, expense_id='exp1', minutes_ago=60):
        receipt = Receipt.objects.create(user_id=user_id, image=make_image_file(), expense_id=expense_id)
        Receipt.objects.filter(pk=receipt.pk).update(created_at=timezone.now() - timedelta(minutes=minutes_ago))
        return Receipt.objects.get(pk=receipt.pk)

    def reconcile(self, expense_ids):
        return self.client.post(self.url, {'expense_ids': expense_ids}, format='json')

    def test_deletes_orphan_receipt_and_file(self):
        orphan = self.make_receipt(expense_id='deleted-expense')
        storage, name = orphan.image.storage, orphan.image.name
        self.authenticate()

        response = self.reconcile(['still-there'])

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data, {'deleted': 1})
        self.assertFalse(Receipt.objects.filter(pk=orphan.pk).exists())
        self.assertFalse(storage.exists(name))

    def test_keeps_receipts_of_existing_expenses(self):
        kept = self.make_receipt(expense_id='still-there')
        self.authenticate()

        response = self.reconcile(['still-there'])

        self.assertEqual(response.data, {'deleted': 0})
        self.assertTrue(Receipt.objects.filter(pk=kept.pk).exists())

    def test_keeps_standalone_receipts_without_expense(self):
        standalone = self.make_receipt(expense_id='')
        self.authenticate()

        self.reconcile([])

        self.assertTrue(Receipt.objects.filter(pk=standalone.pk).exists())

    def test_keeps_recent_upload_within_grace_period(self):
        recent = self.make_receipt(expense_id='being-saved', minutes_ago=2)
        self.authenticate()

        response = self.reconcile([])

        self.assertEqual(response.data, {'deleted': 0})
        self.assertTrue(Receipt.objects.filter(pk=recent.pk).exists())

    def test_never_touches_other_users_receipts(self):
        others = self.make_receipt(user_id=OTHER_USER_ID, expense_id='their-expense')
        self.authenticate()

        response = self.reconcile([])

        self.assertEqual(response.data, {'deleted': 0})
        self.assertTrue(Receipt.objects.filter(pk=others.pk).exists())

    def test_requires_authentication(self):
        orphan = self.make_receipt(expense_id='deleted-expense')

        response = self.reconcile([])

        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)
        self.assertTrue(Receipt.objects.filter(pk=orphan.pk).exists())

    def test_rejects_invalid_body(self):
        orphan = self.make_receipt(expense_id='deleted-expense')
        self.authenticate()

        for body in [{}, {'expense_ids': 'exp1'}, {'expense_ids': ['../x']}, {'expense_ids': ['x' * 129]}]:
            response = self.client.post(self.url, body, format='json')
            self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST, body)
            self.assertIn('expense_ids', response.data)
        self.assertTrue(Receipt.objects.filter(pk=orphan.pk).exists())
