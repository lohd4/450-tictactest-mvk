# prod has fewer knobs than staging on purpose: no SSH variables at all, because
# there is no scenario in which SSH to production is the right answer. The
# module would refuse them anyway.

variable "aws_region" {
  description = "AWS region. The Learner Lab is pinned to us-east-1."
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = <<-EOT
    Sized from measured load. staging runs the same type, so a memory
    measurement there carries over. Grow this only with a number behind it -
    "grösser als staging darf prod nur in der Menge sein, nicht in der Art".
  EOT
  type        = string
  default     = "t3.micro"
}

variable "ttyd_max_clients" {
  description = "Simultaneous games. Raise it once a load measurement justifies it."
  type        = number
  default     = 10
}
