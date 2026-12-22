# FILE EVENTS PERMISSIONS
locals {
  permissions = [
    "Storage Account Contributor",
    "Storage Blob Data Contributor",
    "Storage Queue Data Contributor",
    "EventGrid EventSubscription Contributor"
  ]
}

# RESOURCE GROUP
data "azurerm_resource_group" "cdebite" {
  name = "rg-cdebite"
}

# STORAGE ACCOUNT
resource "azurerm_storage_account" "cdebite" {
  name                            = "cdebitedata2026"
  resource_group_name             = data.azurerm_resource_group.cdebite.name
  location                        = data.azurerm_resource_group.cdebite.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  is_hns_enabled                  = true
  allow_nested_items_to_be_public = false
}

# CDE-BITE STORAGE CONTAINER
resource "azurerm_storage_container" "cdebite" {
  name                  = "cdebite"
  storage_account_id    = azurerm_storage_account.cdebite.id
  container_access_type = "private"
}

# LANDING LAYER
resource "azurerm_storage_data_lake_gen2_path" "landing" {
  path               = "landing"
  filesystem_name    = azurerm_storage_container.cdebite.name
  storage_account_id = azurerm_storage_account.cdebite.id
  resource           = "directory"
}

resource "azurerm_storage_data_lake_gen2_path" "landing_s3" {
  path               = "landing/s3"
  filesystem_name    = azurerm_storage_container.cdebite.name
  storage_account_id = azurerm_storage_account.cdebite.id
  resource           = "directory"

  depends_on = [
    azurerm_storage_data_lake_gen2_path.landing
  ]
}

resource "azurerm_storage_data_lake_gen2_path" "landing_postgres" {
  path               = "landing/postgres"
  filesystem_name    = azurerm_storage_container.cdebite.name
  storage_account_id = azurerm_storage_account.cdebite.id
  resource           = "directory"

  depends_on = [
    azurerm_storage_data_lake_gen2_path.landing
  ]
}

resource "azurerm_storage_data_lake_gen2_path" "landing_google_sheets" {
  path               = "landing/google_sheets"
  filesystem_name    = azurerm_storage_container.cdebite.name
  storage_account_id = azurerm_storage_account.cdebite.id
  resource           = "directory"

  depends_on = [
    azurerm_storage_data_lake_gen2_path.landing
  ]
}


# BRONZE LAYER
resource "azurerm_storage_data_lake_gen2_path" "bronze" {
  path               = "bronze"
  filesystem_name    = azurerm_storage_container.cdebite.name
  storage_account_id = azurerm_storage_account.cdebite.id
  resource           = "directory"
}

resource "azurerm_storage_data_lake_gen2_path" "s3" {
  path               = "bronze/s3"
  filesystem_name    = azurerm_storage_container.cdebite.name
  storage_account_id = azurerm_storage_account.cdebite.id
  resource           = "directory"

  depends_on = [
    azurerm_storage_data_lake_gen2_path.bronze
  ]
}

resource "azurerm_storage_data_lake_gen2_path" "postgres" {
  path               = "bronze/postgres"
  filesystem_name    = azurerm_storage_container.cdebite.name
  storage_account_id = azurerm_storage_account.cdebite.id
  resource           = "directory"

  depends_on = [
    azurerm_storage_data_lake_gen2_path.bronze
  ]
}

resource "azurerm_storage_data_lake_gen2_path" "google_sheets" {
  path               = "bronze/google_sheets"
  filesystem_name    = azurerm_storage_container.cdebite.name
  storage_account_id = azurerm_storage_account.cdebite.id
  resource           = "directory"

  depends_on = [
    azurerm_storage_data_lake_gen2_path.bronze
  ]
}

# UNITY CATALOG MANAGED STORAGE DIRECTORY
resource "azurerm_storage_data_lake_gen2_path" "catalog_managed" {
  path               = "catalog_managed"
  filesystem_name    = azurerm_storage_container.cdebite.name
  storage_account_id = azurerm_storage_account.cdebite.id
  resource           = "directory"
}

# DATABRICKS WORKSPACE
resource "azurerm_databricks_workspace" "cdebite" {
  name                        = "dbw-cdebite"
  resource_group_name         = data.azurerm_resource_group.cdebite.name
  location                    = data.azurerm_resource_group.cdebite.location
  sku                         = "premium"
  managed_resource_group_name = "rg-cdebite-databricks-managed"

  tags = {
    Environment = "Development"
    Project     = "CDE-BITE"
  }
}

# DATABRICKS ACCESS CONNECTOR
resource "azurerm_databricks_access_connector" "cdebite" {
  name                = "ac-cdebite"
  resource_group_name = data.azurerm_resource_group.cdebite.name
  location            = data.azurerm_resource_group.cdebite.location

  identity {
    type = "SystemAssigned"
  }

  tags = {
    Environment = "Development"
    Project     = "CDE-BITE"
  }
}

# EXISTING STORAGE DATA ACCESS
resource "azurerm_role_assignment" "databricks_storage" {
  scope                = azurerm_storage_account.cdebite.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_databricks_access_connector.cdebite.identity[0].principal_id
}

# ADDITIONAL FILE EVENTS PERMISSIONS
resource "azurerm_role_assignment" "databricks_file_events" {
  for_each = {
    for permission in local.permissions :
    permission => permission
    if permission != "Storage Blob Data Contributor"
  }

  scope = each.value == "EventGrid EventSubscription Contributor" ? (
    data.azurerm_resource_group.cdebite.id
    ) : (
    azurerm_storage_account.cdebite.id
  )

  role_definition_name = each.value
  principal_id         = azurerm_databricks_access_connector.cdebite.identity[0].principal_id
}
