output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "lake_dfs_endpoint" {
  value = azurerm_storage_account.lake.primary_dfs_endpoint
}

output "databricks_workspace_url" {
  value = "https://${azurerm_databricks_workspace.main.workspace_url}"
}

output "data_factory_id" {
  value = azurerm_data_factory.main.id
}

output "data_factory_linked_service" {
  value = azurerm_data_factory_linked_service_azure_databricks.main.name
}

output "data_factory_name" {
  value = azurerm_data_factory.main.name
}

output "lake_storage_account_name" {
  value = azurerm_storage_account.lake.name
}
