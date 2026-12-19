variable "use_emulator" {
  description = "Use the local AWS Emulator instead of real AWS."
  type        = bool
  default     = false
}

variable "aws_region" {
  description = "AWS deployment region."
  type        = string
  default     = "us-east-1"
}

variable "project_tag" {
  description = "Required project cost allocation tag."
  type        = string
  default     = "barakat-2026-capstone"
}

variable "student_id" {
  description = "Sanitized student ID used in resource naming."
  type        = string
  default     = "altsoebar0260303"
}
