# Reusable Azure data platform used by every pipeline in this repository:
# one resource group, an ADLS Gen2 data lake with bronze/silver/gold containers,
# a Databricks workspace that reaches the lake through a managed identity (no keys),
# and a Data Factory with its own identity to schedule the daily run.
#
# Everything lives in a single resource group, so `terraform destroy` removes it all.

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.81"
    }
  }
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.name}"
  location = var.location
  tags     = var.tags
}

resource "azurerm_storage_account" "lake" {
  name                            = var.storage_account_name
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_kind                    = "StorageV2"
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  is_hns_enabled                  = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = var.tags
}

resource "azurerm_storage_container" "layers" {
  for_each              = toset(["bronze", "silver", "gold"])
  name                  = each.key
  storage_account_id    = azurerm_storage_account.lake.id
  container_access_type = "private"
}

resource "azurerm_databricks_access_connector" "lake" {
  name                = "ac-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = var.tags

  identity {
    type = "SystemAssigned"
  }
}

# Least privilege: the connector can read and write blobs in this storage account only.
resource "azurerm_role_assignment" "connector_lake" {
  scope                = azurerm_storage_account.lake.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_databricks_access_connector.lake.identity[0].principal_id
}

resource "azurerm_databricks_workspace" "main" {
  name                        = "dbw-${var.name}"
  resource_group_name         = azurerm_resource_group.main.name
  location                    = azurerm_resource_group.main.location
  sku                         = "premium"
  managed_resource_group_name = "databricks-rg-${var.name}"
  tags                        = var.tags
}

resource "azurerm_data_factory" "main" {
  name                = "adf-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = var.tags

  identity {
    type = "SystemAssigned"
  }
}

# Data Factory starts Databricks jobs with its managed identity.
resource "azurerm_role_assignment" "adf_databricks" {
  scope                = azurerm_databricks_workspace.main.id
  role_definition_name = "Contributor"
  principal_id         = azurerm_data_factory.main.identity[0].principal_id
}

resource "azurerm_data_factory_linked_service_azure_databricks" "main" {
  name                       = "ls_databricks"
  data_factory_id            = azurerm_data_factory.main.id
  adb_domain                 = "https://${azurerm_databricks_workspace.main.workspace_url}"
  msi_work_space_resource_id = azurerm_databricks_workspace.main.id

  # A job cluster per run: it starts for the run and shuts down afterwards (no idle cost).
  new_cluster_config {
    node_type             = var.databricks_node_type
    cluster_version       = var.databricks_runtime
    min_number_of_workers = 1
    max_number_of_workers = 1
  }
}
