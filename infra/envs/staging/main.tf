# staging - the environment that already existed.
#
# Until Auftrag 324-2 this was the whole configuration, living directly in
# infra/. The resources are unchanged; they just moved into
# ../../modules/tictactest and are instantiated from here. The moved blocks in
# moved.tf are what tells Terraform that, so the existing instance, the Elastic
# IP and both buckets are kept rather than rebuilt.
#
#   terraform -chdir=infra/envs/staging init
#   terraform -chdir=infra/envs/staging plan

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.60.0, < 7.0.0"
    }
  }

  # State stays local, one file per environment directory. The Learner Lab has
  # no long-lived S3 bucket or DynamoDB table to host a remote backend, and a
  # remote backend would need credentials that expire every few hours. The
  # separation that matters for Auftrag 324-2 - "a destroy on staging must not
  # touch prod" - is already achieved by two separate directories with two
  # separate state files. Documented in docs/environments.md.
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "tictactest"
      Environment = "staging"
      ManagedBy   = "Terraform"
      Repo        = "lohd4/450-tictactest-mvk"
    }
  }
}

module "tictactest" {
  source = "../../modules/tictactest"

  environment = "staging"
  aws_region  = var.aws_region

  # The buckets predate the environment split and their names are part of the
  # public play URL, which Teil 2 requires to stay the same. Renaming an S3
  # bucket is a destroy and a create, so staging keeps the historical prefix and
  # is identified by its Environment tag instead. See the variable's own
  # documentation in modules/tictactest/variables.tf.
  bucket_name_prefix = "tictactest"

  # Same shape as prod, or a measurement here says nothing about there.
  instance_type = var.instance_type

  # Allowed to be smaller than prod: it changes how many players fit, not how
  # the application behaves.
  ttyd_max_clients = var.ttyd_max_clients

  # staging has to be destroyable - Teil 3 proves the isolation by tearing it
  # down and building it back up while prod keeps serving.
  deletion_protection = false
  frontend_versioning = false

  # Off by default. Set it in terraform.tfvars to your own address while you
  # debug on the box, then set it back.
  ssh_ingress_cidrs = var.ssh_ingress_cidrs
  ssh_key_name      = var.ssh_key_name
}
