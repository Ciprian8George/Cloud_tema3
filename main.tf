# main.tf

# 1. Configure the Azure Provider
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
  skip_provider_registration = true
}

# 2. Random String for unique names
resource "random_string" "rnd" {
  length  = 5
  special = false
  upper   = false
  numeric = true
}

locals {
  rg_name     = "Homework2-RG-${random_string.rnd. result}"
  loc         = "germanywestcentral"
  plan_name   = "homework-plan-${random_string.rnd.result}"
  app_name    = "homework-app-${random_string.rnd. result}"
  db_name     = "homework-db-${random_string.rnd.result}"
}

# 3. Resource Group
resource "azurerm_resource_group" "rg" {
  name     = local.rg_name
  location = local.loc
}

# 4. Cosmos DB Account
resource "azurerm_cosmosdb_account" "db" {
    name                = local.db_name
    location            = azurerm_resource_group.rg. location
    resource_group_name = azurerm_resource_group.rg.name
    offer_type          = "Standard"
    kind                = "GlobalDocumentDB"

    free_tier_enabled   = false 

    consistency_policy {
        consistency_level = "Session"
    }

    geo_location {
        location          = local.loc
        failover_priority = 0
    }

    public_network_access_enabled = true

    lifecycle {
        ignore_changes = [ip_range_filter]
    }
}

# 5. Cosmos DB Database
resource "azurerm_cosmosdb_sql_database" "database" {
  name                = "WebAppDB"
  resource_group_name = azurerm_cosmosdb_account.db.resource_group_name
  account_name        = azurerm_cosmosdb_account.db.name
}

# 6. Cosmos DB Container
resource "azurerm_cosmosdb_sql_container" "container" {
  name                = "Items"
  resource_group_name = azurerm_cosmosdb_account.db.resource_group_name
  account_name        = azurerm_cosmosdb_account.db.name
  database_name       = azurerm_cosmosdb_sql_database.database.name
  partition_key_path  = "/id"
  
  indexing_policy {
    indexing_mode = "consistent"

    included_path {
      path = "/*"
    }
  }
}

# 7. App Service Plan (B1 Tier)
resource "azurerm_service_plan" "plan" {
  name                = local.plan_name
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  os_type             = "Linux"
  sku_name            = "B1"
}

resource "azurerm_application_insights" "appinsights" {
  name                = "homework-appinsights-${random_string.rnd.result}"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  application_type    = "web"
}

# 8. Web App (Python 3.11)
resource "azurerm_linux_web_app" "app" {
  name                = local.app_name
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_service_plan.plan.location
  service_plan_id     = azurerm_service_plan.plan.id

  site_config {
    application_stack {
      python_version = "3.11"
    }
    
    # Startup command pentru Flask cu Gunicorn
    app_command_line = "gunicorn --bind=0.0.0.0:8000 --timeout 600 app:app"
  }

  app_settings = {
    "COSMOS_ENDPOINT"                     = azurerm_cosmosdb_account.db.endpoint
    "COSMOS_KEY"                          = azurerm_cosmosdb_account.db.primary_key
    "SCM_DO_BUILD_DURING_DEPLOYMENT"      = "true"
    "ENABLE_ORYX_BUILD"                   = "true"
    "FLASK_APP"                           = "app.py"
    "WEBSITES_CONTAINER_START_TIME_LIMIT" = "1800"

    # LINIA NOUĂ PENTRU TELEMETRIE:
    "APPLICATIONINSIGHTS_CONNECTION_STRING" = azurerm_application_insights.appinsights.connection_string
  }
}

# 9. AUTOMATION:  Lock down Firewall
resource "null_resource" "firewall_lockdown" {
  depends_on = [
    azurerm_linux_web_app.app, 
    azurerm_cosmosdb_account.db,
    azurerm_cosmosdb_sql_container.container
  ]

  triggers = {
    app_ips = join(",", azurerm_linux_web_app.app.possible_outbound_ip_address_list)
  }

  provisioner "local-exec" {
    command = "az cosmosdb update --name ${azurerm_cosmosdb_account.db.name} --resource-group ${azurerm_resource_group.rg.name} --ip-range-filter \"${join(",", azurerm_linux_web_app.app.possible_outbound_ip_address_list)}\" --public-network-access Enabled"
  }
}

# 10. Outputs
output "webapp_name" {
  value = azurerm_linux_web_app.app.name
}

output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "webapp_url" {
  value = "https://${azurerm_linux_web_app.app.default_hostname}"
}

output "cosmos_endpoint" {
  value = azurerm_cosmosdb_account. db.endpoint
  sensitive = true
}