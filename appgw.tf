
# creating public ip for app gateway
resource "azurerm_public_ip" "appgw_public_ip" {
  name                = "appgw-public-ip-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.webapp-rg.name
  location            = azurerm_resource_group.webapp-rg.location
  allocation_method   = "Static"
  sku                 = "Standard"
}


# creating the app gateway
resource "azurerm_application_gateway" "appgw" {
  name = "appgw-${local.name_prefix}"

  depends_on          = [azurerm_web_application_firewall_policy.waf]
  resource_group_name = azurerm_resource_group.webapp-rg.name
  location            = azurerm_resource_group.webapp-rg.location
  firewall_policy_id  = azurerm_web_application_firewall_policy.waf.id
  sku {
    name     = "WAF_v2"
    tier     = "WAF_v2"
    capacity = 1
  }
  gateway_ip_configuration {
    name      = "appgw-ip-config"
    subnet_id = azurerm_subnet.subnet["snet-agw"].id
  }
  frontend_port {
    name = "appgw-frontend-port"
    port = 80
  }
  frontend_ip_configuration {
    name                 = "appgw-frontend-ip"
    public_ip_address_id = azurerm_public_ip.appgw_public_ip.id
  }

  backend_address_pool {
    name  = "appgw-backend-pool"
    fqdns = [azurerm_linux_web_app.webapp.default_hostname]
  }

  backend_http_settings {
    name                                = "appgw-backend-http-settings"
    cookie_based_affinity               = "Disabled"
    port                                = 443
    protocol                            = "Https"
    request_timeout                     = 20
    pick_host_name_from_backend_address = true
  }

  http_listener {
    name                           = "appgw-http-listener"
    frontend_ip_configuration_name = "appgw-frontend-ip"
    frontend_port_name             = "appgw-frontend-port"
    protocol                       = "Http"
  }

  request_routing_rule {
    name                       = "appgw-routing-rule"
    rule_type                  = "Basic"
    http_listener_name         = "appgw-http-listener"
    backend_address_pool_name  = "appgw-backend-pool"
    backend_http_settings_name = "appgw-backend-http-settings"
    priority                   = 9
  }

  #   waf_configuration {
  #     enabled          = true
  #     firewall_mode    = "Prevention"
  #     rule_set_type    = "OWASP"
  #     rule_set_version = "3.2"
  #   }
}

resource "azurerm_web_application_firewall_policy" "waf" {
  name                = "waf-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.webapp-rg.name
  location            = azurerm_resource_group.webapp-rg.location

  # Managed OWASP rules (replaces your old rule_set_type/version)
  managed_rules {
    managed_rule_set {
      type    = "OWASP"
      version = "3.2"
    }
  }

  # Replaces your old firewall_mode = "Prevention" + enabled = true
  policy_settings {
    enabled                     = true
    mode                        = "Prevention"
    request_body_check          = true
    file_upload_limit_in_mb     = 100
    max_request_body_size_in_kb = 128
  }

  tags = local.common_tags
}