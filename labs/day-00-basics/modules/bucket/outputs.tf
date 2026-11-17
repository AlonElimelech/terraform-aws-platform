output "bucket_name" {
  description = "Full bucket name, including the generated suffix."
  value       = aws_s3_bucket.this.bucket
}

# TODO 6: add an output "bucket_arn" so callers of this module can use the bucket's ARN.
