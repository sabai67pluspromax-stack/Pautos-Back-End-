"""add map pins GCash and payments

Revision ID: 6be874a70c38
Revises: a3ce84a99c8b
Create Date: 2026-12-01 17:50:26.471000

"""
from alembic import op
import sqlalchemy as sa


revision = "6be874a70c38"
down_revision = "a3ce84a99c8b"
branch_labels = None
depends_on = None


def upgrade():
    with op.batch_alter_table("rider", schema=None) as batch_op:
        batch_op.add_column(sa.Column("gcash_qr_file", sa.String(length=255), nullable=True))
        batch_op.add_column(sa.Column("gcash_name", sa.String(length=150), nullable=True))

    with op.batch_alter_table("delivery_request", schema=None) as batch_op:
        batch_op.add_column(sa.Column("pickup_lat", sa.Numeric(precision=10, scale=7), nullable=True))
        batch_op.add_column(sa.Column("pickup_lng", sa.Numeric(precision=10, scale=7), nullable=True))
        batch_op.add_column(sa.Column("dropoff_lat", sa.Numeric(precision=10, scale=7), nullable=True))
        batch_op.add_column(sa.Column("dropoff_lng", sa.Numeric(precision=10, scale=7), nullable=True))
        batch_op.add_column(sa.Column("payment_status", sa.String(length=20), nullable=False, server_default="unpaid"))
        batch_op.add_column(sa.Column("payment_method", sa.String(length=20), nullable=True))
        batch_op.add_column(sa.Column("payment_reference", sa.String(length=100), nullable=True))

    with op.batch_alter_table("delivery_request", schema=None) as batch_op:
        batch_op.alter_column("payment_status", server_default=None)


def downgrade():
    with op.batch_alter_table("delivery_request", schema=None) as batch_op:
        batch_op.drop_column("payment_reference")
        batch_op.drop_column("payment_method")
        batch_op.drop_column("payment_status")
        batch_op.drop_column("dropoff_lng")
        batch_op.drop_column("dropoff_lat")
        batch_op.drop_column("pickup_lng")
        batch_op.drop_column("pickup_lat")

    with op.batch_alter_table("rider", schema=None) as batch_op:
        batch_op.drop_column("gcash_name")
        batch_op.drop_column("gcash_qr_file")
