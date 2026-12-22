terraform {
  backend "azurerm" {
    resource_group_name  = "rg-cdebite"
    storage_account_name = "cdebite"
    container_name       = "tfstate"
    key                  = "cdebite.tfstate"

    use_azuread_auth = true
    use_cli          = true
  }
}