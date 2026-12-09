terraform {
  # 1.9 is the floor, not 1.8: the guard rails in variables.tf (prod must not
  # open SSH, prod must not have a key pair) are validation blocks that read
  # another variable, and cross-variable validation only exists from 1.9 on.
  required_version = ">= 1.9.0"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # Upper bound on purpose: a new major version of the provider may rename
      # or remove arguments, and this configuration must keep working for the
      # whole module without a surprise rewrite.
      version = ">= 5.60.0, < 7.0.0"
    }
  }
}

# No `provider` block here. A module that configures its own provider cannot be
# instantiated twice with different settings, and it drags its configuration
# into every state that uses it. The provider (region, default_tags) is
# configured once per environment in infra/envs/<env>/main.tf and inherited.
