
resource "azurerm_log_analytics_workspace" "log_analytics" {
  name                = "log-analytics-${local.name_prefix}"
  location            = azurerm_resource_group.webapp-rg.location
  resource_group_name = azurerm_resource_group.webapp-rg.name
  sku                 = "PerGB2018"
  retention_in_days   = 30

  tags = local.common_tags
}

# create application insights for the webapp
resource "azurerm_application_insights" "app_insights" {
  name                = "app-insights-${local.name_prefix}"
  location            = azurerm_resource_group.webapp-rg.location
  resource_group_name = azurerm_resource_group.webapp-rg.name
  workspace_id        = azurerm_log_analytics_workspace.log_analytics.id
  application_type    = "web"
  tags                = local.common_tags
}

# adding diagnostic settings to the application gateway to send logs to log analytics workspace
resource "azurerm_monitor_diagnostic_setting" "appgw_diagnostic" {
  name                       = "appgw-diagnostic-${local.name_prefix}"
  target_resource_id         = azurerm_application_gateway.appgw.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.log_analytics.id

  enabled_log {
    category = "ApplicationGatewayAccessLog"
  }
  enabled_log {
    category = "ApplicationGatewayPerformanceLog"
  }
  enabled_log {
    category = "ApplicationGatewayFirewallLog"
  }

  # shipping metrics to log analytics workspace
  enabled_metric {
    category = "AllMetrics"
  }
}

# adding diagnostic settings for the keyvault to send logs to log analytics workspace
resource "azurerm_monitor_diagnostic_setting" "keyvault_diagnostic" {
  name                       = "keyvault-diagnostic-${local.name_prefix}"
  target_resource_id         = azurerm_key_vault.key_vault.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.log_analytics.id

  enabled_log {
    category = "AuditEvent"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}

# adding diagnostic settings for the webapp to send logs to log analytics workspace
resource "azurerm_monitor_diagnostic_setting" "webapp_diagnostic" {
  name                       = "webapp-diagnostic-${local.name_prefix}"
  target_resource_id         = azurerm_linux_web_app.webapp.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.log_analytics.id

  enabled_log {
    category = "AppServiceConsoleLogs"
  }
  enabled_log {
    category = "AppServiceHTTPLogs"
  }
  enabled_log {
    category = "AppServiceAppLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}

# create action group for alerting
resource "azurerm_monitor_action_group" "action_group" {
  name                = "action-group-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.webapp-rg.name
  short_name          = "webapp-alert"

  email_receiver {
    name                    = "email-receiver"
    email_address           = var.alert_email
    use_common_alert_schema = true
  }
}

# create an alert rule when app gateway see unhealthy backend host
resource "azurerm_monitor_metric_alert" "appgw_unhealthy" {
  name                = "appgw-unhealthy-alert-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.webapp-rg.name
  scopes              = [azurerm_application_gateway.appgw.id]
  description         = "Alert when app gateway sees unhealthy backend host"
  severity            = 2
  frequency           = "PT1M" # check every 1 minute
  window_size         = "PT5M" # over a window of 5 minutes

  criteria {
    metric_namespace = "Microsoft.Network/applicationGateways"
    metric_name      = "UnhealthyHostCount"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 0 # any unhealthy host will trigger the alert
  }

  action {
    action_group_id = azurerm_monitor_action_group.action_group.id
  }
}
