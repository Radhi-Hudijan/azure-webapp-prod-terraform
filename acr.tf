# create azure container registry
resource "azurerm_container_registry" "acr" {

  name                          = replace("acr-${local.name_prefix}", "-", "") #remove the hyphen from the name to meet the naming requirement of ACR
  resource_group_name           = azurerm_resource_group.webapp-rg.name
  location                      = azurerm_resource_group.webapp-rg.location
  sku                           = "Premium"
  admin_enabled                 = false
  public_network_access_enabled = false

  tags = local.common_tags
}


# creating a private endpoint for the azure container registry
resource "azurerm_private_endpoint" "acr-private-endpoint" {
  name                = "acr-private-endpoint-${local.name_prefix}"
  location            = azurerm_resource_group.webapp-rg.location
  resource_group_name = azurerm_resource_group.webapp-rg.name
  subnet_id           = azurerm_subnet.subnet["snet-pe"].id

  private_service_connection {
    name                           = "acr-private-service-connection-${local.name_prefix}"
    private_connection_resource_id = azurerm_container_registry.acr.id
    is_manual_connection           = false
    subresource_names              = ["registry"]
  }

  private_dns_zone_group {
    name                 = "acr-private-dns-zone-group-${local.name_prefix}"
    private_dns_zone_ids = [azurerm_private_dns_zone.private_dns_zone["acr"].id]
  }

  tags = local.common_tags
}

# grant the acr pull role to the webapp managed identity to allow the webapp to pull images from the private container registry
resource "azurerm_role_assignment" "acr_pull_role" {
  scope                = azurerm_container_registry.acr.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_linux_web_app.webapp.identity[0].principal_id
}

# grant the acr pull role to the staging slot 
resource "azurerm_role_assignment" "acr_pull_role_staging" {
  scope                = azurerm_container_registry.acr.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_linux_web_app_slot.staging.identity[0].principal_id
}


# ---------------------------------------------------------------
# Seed container images into ACR during apply
# (bridges the gap until CI/CD handles image builds/pushes)
# ---------------------------------------------------------------

resource "null_resource" "seed_acr_images" {
  # Re-run if the ACR changes (e.g. recreated) or if you bump the image list
  triggers = {
    acr_id       = azurerm_container_registry.acr.id
    images_hash  = sha1(jsonencode(var.acr_seed_images))
  }

  # Make sure the ACR exists before we try to import into it
  depends_on = [azurerm_container_registry.acr]

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]
    command     = <<-EOT
      set -e
      %{ for img in var.acr_seed_images ~}
      echo "Importing ${img.source} as ${img.target} ..."
      az acr import \
        --name ${azurerm_container_registry.acr.name} \
        --source ${img.source} \
        --image ${img.target} \
        --force
      %{ endfor ~}
    EOT
  }
}