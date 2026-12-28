variable "subscription_id" {
  description = "Trainer-approved Azure subscription ID"
  type        = string
  sensitive   = true
}

variable "resource_group_name" {
  description = "Existing trainer-assigned resource group"
  type        = string
  default     = "RG-Birlasoft35"
}

variable "location" {
  description = "Trainer-approved Azure region"
  type        = string
  default     = "centralindia"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "lightwatch"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "vm_size" {
  description = "Trainer-approved Azure VM SKU"
  type        = string
}

variable "admin_username" {
  description = "Linux VM administrator username"
  type        = string
  default     = "lightwatchadmin"
}

variable "ssh_public_key" {
  description = "Public SSH key for VM access"
  type        = string
  sensitive   = true
}

variable "ssh_allowed_cidr" {
  description = "Approved team public IP in CIDR format"
  type        = string

  validation {
    condition     = can(cidrhost(var.ssh_allowed_cidr, 0))
    error_message = "Provide a valid IPv4 CIDR range."
  }
}

variable "vnet_address_space" {
  description = "Virtual network address range"
  type        = list(string)
  default     = ["10.20.0.0/16"]
}

variable "subnet_address_prefixes" {
  description = "Subnet address range"
  type        = list(string)
  default     = ["10.20.1.0/24"]
}

variable "tags" {
  description = "Tags applied to Azure resources"
  type        = map(string)

  default = {
    project     = "LightWatch"
    environment = "dev"
    managed_by  = "Terraform"
  }
}
