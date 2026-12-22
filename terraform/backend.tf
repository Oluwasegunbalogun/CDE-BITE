terraform {
  backend "azurerm" {
    storage_account_name = "cdebiteoob"
    container_name       = "tfstate"
    key                  = "cdebite.tfstate"

    use_azuread_auth = true
    use_cli          = true
  }
}