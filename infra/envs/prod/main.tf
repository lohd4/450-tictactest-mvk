# prod - where people actually play.
#
# Same module as staging, so there is no second copy of the infrastructure to
# keep in sync. Everything that differs is visible in this one file, which is
# the point: you can read the whole difference between the two environments in
# twenty lines instead of diffing two directories of HCL.
#
#   terraform -chdir=infra/envs/prod init
#   terraform -chdir=infra/envs/prod apply
#
# There is no moved.tf here: prod is built from nothing, so there is no state
# to migrate.

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.60.0, < 7.0.0"
    }
  }

  # Separate directory, separate state file. This is what makes
  # `terraform -chdir=infra/envs/staging destroy` physically incapable of
  # touching anything in here: the command never loads this state.
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "tictactest"
      Environment = "prod"
      ManagedBy   = "Terraform"
      Repo        = "lohd4/450-tictactest-mvk"
    }
  }
}

module "tictactest" {
  source = "../../modules/tictactest"

  environment = "prod"
  aws_region  = var.aws_region

  # No bucket_name_prefix override: prod is new, so its buckets are born with
  # the correct names (tictactest-prod-artifacts-*, tictactest-prod-frontend-*).

  instance_type    = var.instance_type
  ttyd_max_clients = var.ttyd_max_clients

  # --- the actual differences to staging ------------------------------------

  # Instance cannot be terminated through the AWS API, and a bucket that still
  # holds objects refuses to be destroyed. See the long comment on
  # variable "deletion_protection" for why this is not lifecycle.prevent_destroy.
  deletion_protection = true

  # An overwritten or deleted frontend file can be restored without redeploying.
  frontend_versioning = true

  # Not configurable here, and not by accident: the module refuses to plan if
  # prod is given either of these. "Kein Mensch auf der Box" is enforced by the
  # configuration, not by discipline.
  #   ssh_ingress_cidrs = []
  #   ssh_key_name      = null
}
