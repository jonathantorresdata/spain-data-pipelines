# Azure deployment of the unemployment pipeline.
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
  name = "unemployment"
  tags = {
    project  = "spain-data-pipelines"
    pipeline = local.name
  }
  # Notebook that runs extract.py into bronze and then `dbt build` (staging -> silver -> gold).
  notebook_path = "/Shared/${local.name}/run_pipeline"
}

module "platform" {
  source               = "../../../infra/modules/azure-data-platform"
  name                 = local.name
  storage_account_name = "stunemploymentjt"
  tags                 = local.tags
}

# One activity: run the pipeline notebook on a job cluster (starts for the run, stops after it).
resource "azurerm_data_factory_pipeline" "monthly_load" {
  name            = "pl_${local.name}_monthly"
  data_factory_id = module.platform.data_factory_id
  description     = "Extract the latest SEPE month to bronze and rebuild silver and gold."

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
        retry                  = 2
        retryIntervalInSeconds = 600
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

# SEPE publishes each month's figures in the first days of the next month:
# run on day 6 at 06:00 UTC. The extract is idempotent, so a rerun is harmless.
resource "azurerm_data_factory_trigger_schedule" "monthly" {
  name            = "tr_${local.name}_monthly"
  data_factory_id = module.platform.data_factory_id
  pipeline_name   = azurerm_data_factory_pipeline.monthly_load.name
  frequency       = "Month"
  interval        = 1
  activated       = true

  schedule {
    days_of_month = [6]
    hours         = [6]
    minutes       = [0]
  }
}

output "resource_group_name" {
  value = module.platform.resource_group_name
}

output "databricks_workspace_url" {
  value = module.platform.databricks_workspace_url
}

output "data_factory_name" {
  value = module.platform.data_factory_name
}
