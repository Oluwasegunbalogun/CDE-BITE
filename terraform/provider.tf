
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }

    airbyte = {
      source  = "airbytehq/airbyte"
      version = "~> 1.3"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = "90bfa97c-3005-4955-8b20-572ecfb4d4b8"
}

provider "airbyte" {
  bearer_auth = var.airbyte_api_key
}
