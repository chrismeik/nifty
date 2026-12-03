variable "bucket_name" {
  description = "The lane's bucket (S3_COPY_BUCKET), e.g. veratree-bot-sandbox"
  type        = string
}

variable "project" {
  description = "Project home name, e.g. bot or nifty"
  type        = string
}

variable "environment" {
  description = "Deployment lane (ENVIRONMENT), e.g. sandbox or prod"
  type        = string
}

variable "region" {
  description = "AWS region for the lane's resources"
  type        = string
}

variable "project_home" {
  description = "Path to the project home, scanned for product.json \"domain\" fields (set by tf.sh)"
  type        = string
}

variable "server_instance_name" {
  description = "Name tag of the EC2 instance serving this project's domains (SERVER_INSTANCE_NAME). Empty: no Elastic IP or DNS records are managed in this lane."
  type        = string
  default     = ""
}
