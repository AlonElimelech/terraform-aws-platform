output "instance_id" {
  description = "ID of the web server."
  value       = aws_instance.web.id
}

# TODO 7: output "web_url" whose value is "http://<public IP of aws_instance.web>".

# TODO 8: output "bucket_arn" that passes through the module's bucket_arn output.
# Hint: module outputs are read as module.<module name>.<output name>
