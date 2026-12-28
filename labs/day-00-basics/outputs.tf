output "instance_id" {
  description = "ID of the web server."
  value       = aws_instance.web.id
}

output "web_url" {
  description = "URL of the web server."
  value       = "http://${aws_instance.web.public_ip}"
}

output "bucket_arn" {
  description = "ARN of the S3 bucket."
  value       = module.artifacts.bucket_arn
}
