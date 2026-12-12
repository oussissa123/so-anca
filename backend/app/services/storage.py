"""Stockage objet compatible S3, avec repli sur le système de fichiers local (dev, tests)."""

import os
from pathlib import Path

from ..config import get_settings


def _s3():
    import boto3

    s = get_settings()
    return boto3.client(
        "s3",
        endpoint_url=s.s3_endpoint,
        aws_access_key_id=s.s3_access_key,
        aws_secret_access_key=s.s3_secret_key,
        region_name=s.s3_region,
    )


def put(key: str, data: bytes, content_type: str = "application/octet-stream") -> str:
    s = get_settings()
    if s.s3_endpoint:  # pragma: no cover - nécessite MinIO/S3
        client = _s3()
        try:
            client.head_bucket(Bucket=s.s3_bucket)
        except Exception:
            client.create_bucket(Bucket=s.s3_bucket)
        client.put_object(Bucket=s.s3_bucket, Key=key, Body=data, ContentType=content_type)
        return f"s3://{s.s3_bucket}/{key}"
    path = Path(s.local_storage_dir) / key
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return f"file://{path.resolve()}"


def get(uri: str) -> bytes:
    if uri.startswith("s3://"):  # pragma: no cover
        bucket, key = uri[5:].split("/", 1)
        return _s3().get_object(Bucket=bucket, Key=key)["Body"].read()
    if uri.startswith("file://"):
        return Path(uri[7:]).read_bytes()
    raise ValueError("uri inconnue")


def delete(uri: str) -> None:
    if uri.startswith("file://") and os.path.exists(uri[7:]):
        os.remove(uri[7:])
