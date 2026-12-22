# Azure deployment of the housing_sales pipeline.
#
# The shared module creates the platform (resource group, data lake with bronze/silver/gold,
# Databricks reaching the lake through a managed identity, Data Factory). This file adds what
# is specific to this pipeline: the Data Factory pipeline and its monthly schedule.
#
#   terraform init && terraform apply     # create everything
#   terraform destroy                     # remove everything (one resource group, zero cost left)
#
# Authentication comes from ARM_* environment variables (a service principal), never from this file.

terraform {
  required_version = ">= 1.9"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.81"
    }
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

locals {
  name = "housing_sales"
  tags = {
    project = local.name
    owner   = "jonathantorresdata"
  }
  # Storage account names allow only lowercase letters and digits, 24 characters at most.
  storage_account_name = substr("st${replace(local.name, "_", "")}jt", 0, 24)
  # Notebook that runs extract.py into bronze and then `dbt build` (staging -> silver -> gold).
  notebook_path = "/Shared/${local.name}/run_pipeline"
}

module "platform" {
  source               = "../../../infra/modules/azure-data-platform"
  name                 = local.name
  storage_account_name = local.storage_account_name
  tags                 = local.tags
}

# One activity: run the pipeline notebook on a job cluster (starts for the run, stops after it).
resource "azurerm_data_factory_pipeline" "monthly_load" {
  name            = "pl_${local.name}_monthly"
  data_factory_id = module.platform.data_factory_id
  description     = "Download the INE table 6150, refresh the yearly bronze files and merge the last months into the gold fact."

  activities_json = jsonencode([
    {
      name = "run_pipeline"
      type = "DatabricksNotebook"
      linkedServiceName = {
        referenceName = module.platform.data_factory_linked_service
        type          = "LinkedServiceReference"
      }
      policy = {
        timeout                = "0.02:00:00"
        retry                  = 3
        retryIntervalInSeconds = 900
      }
      typeProperties = {
        notebookPath = local.notebook_path
        baseParameters = {
          lake_endpoint = module.platform.lake_dfs_endpoint
        }
      }
    }
  ])
}

# The INE endpoint always returns the whole table, and it can answer 503 for a while.
# One run per month, late in the month, with 3 retries 15 minutes apart. The extract only
# rewrites the years whose content changed, and the gold fact merges the last 6 months by key
# (lookback window), so a rerun, a manual backfill or a late revision never duplicates rows.
resource "azurerm_data_factory_trigger_schedule" "monthly" {
  name            = "tr_${local.name}_monthly"
  data_factory_id = module.platform.data_factory_id
  pipeline_name   = azurerm_data_factory_pipeline.monthly_load.name
  frequency       = "Month"
  interval        = 1
  activated       = true

  schedule {
    days_of_month = [28]
    hours         = [6]
    minutes       = [0]
  }
}

output "resource_group_name" {
  value = module.platform.resource_group_name
}

output "lake_storage_account_name" {
  value = module.platform.lake_storage_account_name
}

output "databricks_workspace_url" {
  value = module.platform.databricks_workspace_url
}

output "data_factory_name" {
  value = module.platform.data_factory_name
}
