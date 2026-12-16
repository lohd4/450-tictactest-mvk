# Outputs are the interface between the infrastructure and everything else:
# a human who wants to play, and the deployment pipeline.
#
# None of these are confidential. They are public addresses and resource names,
# and the frontend bucket publishes the console URL to every visitor anyway.
# What WOULD be confidential - AWS credentials, the session token, the state
# file - is never an output and never leaves the local machine.
#
# The names are identical in staging and prod on purpose: that is what lets one
# deploy job serve both environments, with only `environment:` differing
# (Auftrag 324-2, Teil 4).

output "environment" {
  description = "Which environment this is. Also served by the instance at /env."
  value       = var.environment
}

output "play_url" {
  description = "Open this to play: the static frontend with the embedded terminal."
  value       = "http://${aws_s3_bucket_website_configuration.frontend.website_endpoint}"
}

output "console_url" {
  description = "The web console itself (nginx in front of ttyd)."
  value       = "http://${aws_eip.console.public_ip}/"
}

output "version_url" {
  description = "Plain-text endpoint reporting the running backend version. Used by the smoke tests."
  value       = "http://${aws_eip.console.public_ip}/version"
}

output "env_url" {
  description = "Plain-text endpoint reporting which environment this is. Used by the smoke tests."
  value       = "http://${aws_eip.console.public_ip}/env"
}

output "frontend_bucket" {
  description = "S3 bucket serving the frontend. The deployment syncs into it."
  value       = aws_s3_bucket.frontend.id
}

output "artifacts_bucket" {
  description = "Private bucket the release artefacts are copied into, and that the instance pulls from."
  value       = aws_s3_bucket.artifacts.id
}

output "instance_id" {
  description = "EC2 instance ID. The deployment targets it with `aws ssm send-command`."
  value       = aws_instance.console.id
}

output "public_ip" {
  description = "Elastic IP of the instance. Stable across Learner Lab sessions."
  value       = aws_eip.console.public_ip
}

output "aws_region" {
  description = "Region everything lives in, so the pipeline does not have to guess."
  value       = var.aws_region
}

# Everything the pipeline needs, in one place. ops/sync-github-env.sh reads this
# and writes it into the GitHub Environment of the same name, so the mapping
# "Terraform output -> GitHub Variable" exists exactly once.
output "github_variables" {
  description = "Values to store as GitHub Actions *Variables* of this environment (not Secrets - none of this is sensitive)."
  value = {
    ENVIRONMENT      = var.environment
    AWS_REGION       = var.aws_region
    INSTANCE_ID      = aws_instance.console.id
    ARTIFACTS_BUCKET = aws_s3_bucket.artifacts.id
    FRONTEND_BUCKET  = aws_s3_bucket.frontend.id
    CONSOLE_URL      = "http://${aws_eip.console.public_ip}/"
    VERSION_URL      = "http://${aws_eip.console.public_ip}/version"
    ENV_URL          = "http://${aws_eip.console.public_ip}/env"
    PLAY_URL         = "http://${aws_s3_bucket_website_configuration.frontend.website_endpoint}"
  }
}
