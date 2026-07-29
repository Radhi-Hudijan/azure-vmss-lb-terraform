variable "allowed_location" {
  description = "The Azure region to deploy resources in."
  type        = string
  default     = "East US"
  validation {
    condition     = contains(["East US", "West Europe", "Southeast Asia"], var.allowed_location)
    error_message = "The allowed_location must be one of: East US, West Europe, Southeast Asia."
  }
}

variable "environment" {
  type        = string
  description = "The environment for the resources."
  default     = "dev"
}