terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }

}

provider "azurerm" {
  features {}
}
resource "azurerm_resource_group" "cdebite" {
  name     = "rg-cdebite"
  location = "francecentral"
}
resource "azurerm_storage_account" "cdebite" {
  name                            = "cdebiteoob"
  resource_group_name             = azurerm_resource_group.cdebite.name
  location                        = azurerm_resource_group.cdebite.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  is_hns_enabled                  = true
  allow_nested_items_to_be_public = false
}

resource "azurerm_storage_container" "cdebite" {
  name                  = "cdebite"
  storage_account_id    = azurerm_storage_account.cdebite.id
  container_access_type = "private"
}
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
