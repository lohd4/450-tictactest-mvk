# Only the knobs a person turns per environment. Everything structural lives in
# the module, so there is no way to accidentally give staging a different shape
# than prod.

variable "aws_region" {
  description = "AWS region. The Learner Lab is pinned to us-east-1."
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "Must match prod, otherwise a memory measurement on staging proves nothing."
  type        = string
  default     = "t3.micro"
}

variable "ttyd_max_clients" {
  description = "Simultaneous games. May be lower than prod - it limits capacity, not behaviour."
  type        = number
  default     = 10
}

variable "ssh_ingress_cidrs" {
  description = <<-EOT
    Temporary debugging access, your own address only, e.g. ["203.0.113.4/32"].
    Set it in terraform.tfvars, apply, debug, set it back to [] and apply again.
  EOT
  type        = list(string)
  default     = []
}

variable "ssh_key_name" {
  description = "EC2 key pair for the temporary SSH access. null = no key."
  type        = string
  default     = null
}
