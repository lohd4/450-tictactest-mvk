# Everything that may differ between staging and prod is a variable. Everything
# that must NOT differ (the resources themselves, the ports, the hardening) is
# not - that is the point of describing the environment once and instantiating
# it twice. See docs/environments.md, "Teil 1 - Ansatz".

variable "environment" {
  description = <<-EOT
    Which environment this instance of the module is. Decides the resource name
    prefix, the Environment tag, and the banner the frontend shows. There is no
    default on purpose: an unlabelled environment is exactly the mistake this
    whole split is meant to prevent.
  EOT
  type        = string

  validation {
    condition     = contains(["staging", "prod"], var.environment)
    error_message = "environment must be \"staging\" or \"prod\" (dev runs locally in the devcontainer, not in AWS)."
  }
}

variable "aws_region" {
  description = "AWS region. The Learner Lab is pinned to us-east-1."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name prefix for all resources and the tag everything is grouped by."
  type        = string
  default     = "tictactest"
}

variable "bucket_name_prefix" {
  description = <<-EOT
    Overrides the `<project>-<environment>` prefix used for the two S3 buckets.

    Only staging sets this, and only to "tictactest": its buckets predate the
    environment split, and an S3 bucket name cannot be changed in place. Letting
    the prefix become "tictactest-staging-" would destroy and recreate both
    buckets, and the public website endpoint - the URL people play on - is
    derived from the bucket name. Auftrag 324-2 Teil 2 requires that URL to
    survive the restructuring, so staging keeps its historical prefix and is
    assigned to its environment by the Environment tag instead.

    prod leaves this null and gets properly prefixed names.
  EOT
  type        = string
  default     = null
}

variable "instance_type" {
  description = <<-EOT
    EC2 instance type. The web console starts one JVM (~45 MiB) per connected
    player, so memory is the limiting factor, not CPU. t3.micro (1 GiB) is
    enough for the ~10 concurrent sessions ttyd is capped at.

    staging must use the same type as prod, or a memory test on staging says
    nothing about prod (docs/environments.md, row "Grösse der Infrastruktur").
  EOT
  type        = string
  default     = "t3.micro"
}

variable "instance_profile_name" {
  description = <<-EOT
    Existing instance profile to attach. The Learner Lab forbids creating IAM
    roles, so the pre-provisioned LabInstanceProfile is looked up as a data
    source instead. It gives the instance SSM access (for deployments without
    SSH) and S3 access (to pull the release artefacts) - no access keys ever
    land on the instance.
  EOT
  type        = string
  default     = "LabInstanceProfile"
}

variable "ssh_ingress_cidrs" {
  description = <<-EOT
    CIDRs allowed to reach port 22. Empty by default: deployments go through
    SSM, so SSH is not needed for normal operation.

    staging may set it to "<my-ip>/32" temporarily for debugging. prod must
    leave it empty - "kein Mensch auf der Box" - which is enforced below.
  EOT
  type        = list(string)
  default     = []

  validation {
    condition     = !contains(var.ssh_ingress_cidrs, "0.0.0.0/0")
    error_message = "Refusing to open SSH to the whole internet. Use your own address, e.g. [\"203.0.113.4/32\"]."
  }

  validation {
    # The environment matrix promises prod has SSH permanently closed. A promise
    # that only lives in a document is a promise nobody checks, so the plan
    # fails instead.
    condition     = var.environment != "prod" || length(var.ssh_ingress_cidrs) == 0
    error_message = "prod must not open SSH. Deployments go through SSM; debug on staging instead."
  }
}

variable "ssh_key_name" {
  description = "Name of an existing EC2 key pair for the optional SSH access. null = no key."
  type        = string
  default     = null

  validation {
    condition     = var.environment != "prod" || var.ssh_key_name == null
    error_message = "prod must not have a key pair - there is no interactive access to the production box."
  }
}

# --- protection -------------------------------------------------------------

variable "deletion_protection" {
  description = <<-EOT
    Protects the instance and the buckets from being thrown away by accident.
    true on prod, false on staging (which has to be destroyable - proving the
    isolation in Teil 3 requires destroying and rebuilding it).

    Why not `lifecycle { prevent_destroy = true }`? Because that argument only
    accepts a literal, not a variable or an expression. In a shared module it
    would therefore apply to BOTH environments or to neither - and protecting
    staging would block the very test the assignment asks for. The protection is
    instead expressed through arguments that DO accept variables:

      * aws_instance.disable_api_termination - AWS itself refuses the
        TerminateInstances call, so this also stops someone clicking Terminate
        in the console, which prevent_destroy would not.
      * aws_s3_bucket.force_destroy = false  - a destroy of a bucket that still
        holds objects fails instead of silently deleting them.

    The one thing prevent_destroy would add - refusing `terraform destroy` at
    plan time - is covered organisationally instead: prod is only ever changed
    through the pipeline, and the prod GitHub Environment requires a reviewer.
    Documented in docs/environments.md.
  EOT
  type        = bool
  default     = false
}

variable "frontend_versioning" {
  description = <<-EOT
    Keeps previous versions of every object in the public frontend bucket, so an
    overwritten or deleted file can be restored. The artefact bucket is versioned
    unconditionally; this is the same safety net for the website, and it is what
    makes "Überschriebene oder gelöschte Frontend-Dateien auf prod lassen sich
    wiederherstellen" true rather than aspirational.
  EOT
  type        = bool
  default     = false
}

# --- web console ------------------------------------------------------------

variable "ttyd_version" {
  description = "Pinned ttyd release. Must match ops/local/fetch-release.sh so local and cloud run the same terminal."
  type        = string
  default     = "1.7.7"
}

variable "ttyd_sha256" {
  description = "SHA-256 of the ttyd binary. The instance refuses to install anything else."
  type        = string
  default     = "8a217c968aba172e0dbf3f34447218dc015bc4d5e59bf51db2f2cd12b7be4f55"
}

variable "ttyd_max_clients" {
  description = <<-EOT
    Maximum simultaneous games. Each one is a JVM of roughly 45 MiB, so this is
    what keeps a 1 GiB instance from being pushed into the OOM killer by the
    eleventh visitor. Measured numbers in docs/webkonsole.md.

    This is the one dimension staging is allowed to be smaller in: it changes how
    many players fit, not how the application behaves.
  EOT
  type        = number
  default     = 10
}

variable "initial_version" {
  description = <<-EOT
    Version the instance starts with on first boot, e.g. "1.2.0". This is only
    a seed so the box is not empty after an apply - afterwards the DEPLOYMENT
    decides which version runs, and the infrastructure never touches it again.
    Leave null to bring the instance up without an application.
  EOT
  type        = string
  default     = null
}
