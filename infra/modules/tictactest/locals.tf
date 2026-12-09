locals {
  # What every resource of this environment is called. staging -> "tictactest-staging".
  name_prefix = "${var.project_name}-${var.environment}"

  # The two S3 buckets are the exception: their names are baked into a public
  # URL and cannot be renamed in place. See variable "bucket_name_prefix".
  bucket_prefix = coalesce(var.bucket_name_prefix, local.name_prefix)

  # prod is the normal case and gets no banner; everything else announces itself
  # so nobody mistakes a test environment for the real one.
  show_environment_banner = var.environment != "prod"
}
