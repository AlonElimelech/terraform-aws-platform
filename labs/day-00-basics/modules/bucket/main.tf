resource "aws_s3_bucket" "this" {
  bucket_prefix = var.name_prefix # AWS appends a random suffix, so the name is globally unique
  force_destroy = true            # ponytail: lab only, lets destroy delete a non-empty bucket. Never in prod.
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket                  = aws_s3_bucket.this.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
