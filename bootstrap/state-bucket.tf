# Day 2 state bucket. Move this file to the folder you choose in Step 2, then fill the TODOs.
# Cost: about $0. The state is a few KB.

resource "aws_s3_bucket" "state" {
  # TODO 1: a unique name that starts with "tfstate-", and protection against terraform destroy
  bucket_prefix = "tfstate-"

  lifecycle {
    prevent_destroy = true
  }

}

resource "aws_s3_bucket_versioning" "state" {
  # TODO 2: keep every old version of the state
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  # TODO 3: encrypt with S3-managed keys (SSE-S3)
  bucket = aws_s3_bucket.state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  # TODO 4: block all public access
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true

}

data "aws_iam_policy_document" "state_tls_only" {
  # TODO 5: deny every S3 action, for everyone, when the request doesn't use HTTPS
  statement {
    sid       = "DenyUnencryptedRequests"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.state.arn, "${aws_s3_bucket.state.arn}/*"]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }

    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}

resource "aws_s3_bucket_policy" "state" {
  bucket = aws_s3_bucket.state.id
  policy = data.aws_iam_policy_document.state_tls_only.json

  # S3 can reject two bucket settings that change at the same moment.
  depends_on = [aws_s3_bucket_public_access_block.state]
}

resource "aws_s3_bucket_lifecycle_configuration" "state" {
  # TODO 6: delete OLD versions after 90 days. The current state must never expire
  bucket = aws_s3_bucket.state.id
  rule {
    id     = "expire-old-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
  depends_on = [aws_s3_bucket_versioning.state]
}

output "state_bucket_name" {
  description = "Name of the state bucket. Every backend block uses it."
  value       = aws_s3_bucket.state.bucket
}
