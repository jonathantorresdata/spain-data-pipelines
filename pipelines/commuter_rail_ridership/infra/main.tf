# Azure deployment of the commuter_rail_ridership pipeline.
#
# The shared module creates the platform (resource group, data lake with bronze/silver/gold,
# Databricks reaching the lake through a managed identity, Data Factory). This file adds what
# is specific to this pipeline: the Data Factory pipeline and its weekly schedule.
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
  name = "commuter_rail_ridership"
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
resource "azurerm_data_factory_pipeline" "weekly_load" {
  name            = "pl_${local.name}_weekly"
  data_factory_id = module.platform.data_factory_id
  description     = "Download the Renfe ridership and station files, keep a dated copy of the station list and run dbt build (including the station snapshot)."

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

# The ridership file is a typical-day profile and rarely changes, but the station list does, and
# the SCD type 2 history only grows when a dated copy of the list is taken. One run per week
# (Monday 05:00 UTC) with 3 retries 15 minutes apart. The extract writes a file only when its
# content changed and the snapshot opens a new version only when a station attribute changed,
# so a retry or a manual rerun the same day never duplicates rows or history.
resource "azurerm_data_factory_trigger_schedule" "weekly" {
  name            = "tr_${local.name}_weekly"
  data_factory_id = module.platform.data_factory_id
  pipeline_name   = azurerm_data_factory_pipeline.weekly_load.name
  frequency       = "Week"
  interval        = 1
  activated       = true

  schedule {
    days_of_week = ["Monday"]
    hours        = [5]
    minutes      = [0]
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
