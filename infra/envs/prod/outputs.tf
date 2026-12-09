# Same output names as staging. That is deliberate: ops/sync-github-env.sh and
# every deploy job read the same names regardless of which environment they are
# pointed at, so there is exactly one code path for both.
output "environment" {
  description = "Which environment this directory manages."
  value       = module.tictactest.environment
}

output "play_url" {
  description = "Open this to play."
  value       = module.tictactest.play_url
}

output "console_url" {
  description = "The web console (nginx in front of ttyd)."
  value       = module.tictactest.console_url
}

output "version_url" {
  description = "Plain-text running backend version."
  value       = module.tictactest.version_url
}

output "env_url" {
  description = "Plain-text environment name, as reported by the instance."
  value       = module.tictactest.env_url
}

output "frontend_bucket" {
  description = "Public website bucket."
  value       = module.tictactest.frontend_bucket
}

output "artifacts_bucket" {
  description = "Private artefact bucket."
  value       = module.tictactest.artifacts_bucket
}

output "instance_id" {
  description = "EC2 instance the deployment targets over SSM."
  value       = module.tictactest.instance_id
}

output "public_ip" {
  description = "Elastic IP of the instance."
  value       = module.tictactest.public_ip
}

output "aws_region" {
  description = "Region everything lives in."
  value       = module.tictactest.aws_region
}

output "github_variables" {
  description = "Everything ops/sync-github-env.sh writes into the GitHub Environment."
  value       = module.tictactest.github_variables
}
