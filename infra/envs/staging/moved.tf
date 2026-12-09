# State migration: infra/ (root) -> infra/envs/staging/ (module.tictactest)
#
# Auftrag 324-2 Teil 2 requires the running environment to become staging
# WITHOUT being rebuilt. Two things changed, and each needs its own answer:
#
#   1. The state FILE moved from infra/terraform.tfstate to
#      infra/envs/staging/terraform.tfstate. That is a copy on disk, done once
#      by hand - see the runbook in docs/environments.md.
#
#   2. Every resource ADDRESS gained a `module.tictactest.` prefix, because the
#      resources are now declared in a module instead of in the root. Without
#      the blocks below, Terraform would see fifteen resources in state that no
#      longer exist in the configuration and fifteen new ones to create: it
#      would destroy the running environment and build a fresh one with a new
#      Elastic IP and new bucket names.
#
# `moved` blocks are used rather than `terraform state mv` on purpose: they are
# declarative, they are reviewed in the pull request like any other change, and
# they work the same on every machine and in CI. `terraform state mv` is a
# one-off command on one person's laptop that nobody can check afterwards.
#
# These blocks can be deleted once the migration has been applied once and
# `terraform plan` is clean - they are then a no-op. Keeping them costs nothing
# and documents where the resources came from, so they stay until the next
# cleanup.

# --- network ----------------------------------------------------------------

moved {
  from = aws_security_group.console
  to   = module.tictactest.aws_security_group.console
}

moved {
  from = aws_vpc_security_group_ingress_rule.http
  to   = module.tictactest.aws_vpc_security_group_ingress_rule.http
}

# Currently zero instances (ssh_ingress_cidrs is empty). Listed anyway so the
# migration still works if someone has SSH temporarily open while applying it.
moved {
  from = aws_vpc_security_group_ingress_rule.ssh
  to   = module.tictactest.aws_vpc_security_group_ingress_rule.ssh
}

moved {
  from = aws_vpc_security_group_egress_rule.all
  to   = module.tictactest.aws_vpc_security_group_egress_rule.all
}

# --- compute ----------------------------------------------------------------

moved {
  from = aws_instance.console
  to   = module.tictactest.aws_instance.console
}

moved {
  from = aws_eip.console
  to   = module.tictactest.aws_eip.console
}

moved {
  from = aws_eip_association.console
  to   = module.tictactest.aws_eip_association.console
}

# --- storage ----------------------------------------------------------------

moved {
  from = aws_s3_bucket.artifacts
  to   = module.tictactest.aws_s3_bucket.artifacts
}

moved {
  from = aws_s3_bucket_public_access_block.artifacts
  to   = module.tictactest.aws_s3_bucket_public_access_block.artifacts
}

moved {
  from = aws_s3_bucket_versioning.artifacts
  to   = module.tictactest.aws_s3_bucket_versioning.artifacts
}

moved {
  from = aws_s3_bucket.frontend
  to   = module.tictactest.aws_s3_bucket.frontend
}

moved {
  from = aws_s3_bucket_website_configuration.frontend
  to   = module.tictactest.aws_s3_bucket_website_configuration.frontend
}

moved {
  from = aws_s3_bucket_ownership_controls.frontend
  to   = module.tictactest.aws_s3_bucket_ownership_controls.frontend
}

moved {
  from = aws_s3_bucket_public_access_block.frontend
  to   = module.tictactest.aws_s3_bucket_public_access_block.frontend
}

moved {
  from = aws_s3_bucket_policy.frontend
  to   = module.tictactest.aws_s3_bucket_policy.frontend
}

moved {
  from = aws_s3_object.frontend_config
  to   = module.tictactest.aws_s3_object.frontend_config
}

# Not listed, and deliberately so: the four data sources (aws_vpc.default,
# aws_subnets.default, aws_ami.al2023, aws_iam_instance_profile.lab). Data
# sources are read fresh on every plan and carry no identity worth preserving.
