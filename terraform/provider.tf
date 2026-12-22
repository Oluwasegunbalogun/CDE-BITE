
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
  subscription_id = "907459a2-aff6-4716-8b4d-50dee86bf640"
}

provider "airbyte" {
  bearer_auth = var.airbyte_api_key
}
