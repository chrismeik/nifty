output "bucket_name" {
  value = aws_s3_bucket.this.bucket
}

output "bucket_arn" {
  value = aws_s3_bucket.this.arn
}

output "server_public_ip" {
  description = "The Elastic IP every managed domain points at (null when this lane manages no server)"
  value       = try(aws_eip.server[0].public_ip, null)
}

output "domains" {
  value = sort(tolist(local.domains))
}
