variable "name" {
  description = "Short pipeline name used in every resource name, e.g. 'unemployment'."
  type        = string
}

variable "storage_account_name" {
  description = "Globally unique storage account name (3-24 lowercase letters and digits)."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.storage_account_name))
    error_message = "Use 3-24 lowercase letters and digits."
  }
}

variable "location" {
  description = "Azure region. Sweden Central accepts new free-trial customers and has every service used here."
  type        = string
  default     = "swedencentral"
}

variable "databricks_node_type" {
  description = "Smallest VM size that fits the free-trial vCPU quota."
  type        = string
  default     = "Standard_D4ds_v5"
}

variable "databricks_runtime" {
  description = "Databricks Runtime (LTS) for job clusters."
  type        = string
  default     = "15.4.x-scala2.12"
}

variable "tags" {
  description = "Tags applied to every resource, used for cost tracking."
  type        = map(string)
  default     = {}
}
