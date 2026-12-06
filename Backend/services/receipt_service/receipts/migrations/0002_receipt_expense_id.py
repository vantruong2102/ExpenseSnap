from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('receipts', '0001_initial'),
    ]

    operations = [
        migrations.AddField(
            model_name='receipt',
            name='expense_id',
            field=models.CharField(blank=True, db_index=True, default='', max_length=128),
        ),
    ]
