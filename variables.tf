variable "project" {
  type    = string
  default = "webapp"
}

variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod"
  }
}

variable "location" {
  type    = string
  default = "west europe"

}

# Full azure region is too long for a resource name since we are following CAF (cloud Adoption framework)
variable "location_abbr" {
  type    = string
  default = "weu"
}

variable "owner" {
  type    = string
  default = "radhi"
}

variable "vnet_address_space" {
  type    = list(string)
  default = ["10.0.0.0/16"]
}

variable "subnets" {
  type = map(object({
    cidr       = string
    delegation = bool
    nsg        = string
    })
  )
  # 3 subnets are defined for the vnet, each with a cidr, delegation and nsg (Application Gateway for , App Service, Private Endpoint)
  default = {
    snet-agw = { cidr = "10.0.1.0/24", delegation = false, nsg = "agw" } # for application gateway, and inbound traffic from the internet, delegation is not required for the subnet to be used by the application gateway
    snet-app = { cidr = "10.0.2.0/24", delegation = true, nsg = "app" }  # for outbound traffic from the app service, delegation is required for the subnet to be used by the app service plan
    snet-pe  = { cidr = "10.0.3.0/24", delegation = false, nsg = "pe" }  # for private endpoints
  }
}

variable "app_service_plan_sku_name" {
  type    = string
  default = "P1v3"
}


// azure sql admin user
variable "sql_admin_username" {
  description = "The username for the Azure SQL Server administrator."
  type        = string
  default     = "sqladmin"
}

// azure sql server location due to limited restriction in west europe
variable "sql_server_location" {
  description = "The location for the Azure SQL Server."
  type        = string
  default     = "Germany West Central"
}


variable "acr_seed_images" {
  description = "Public images to seed into ACR on apply"
  type = list(object({
    source = string # public source image
    target = string # name:tag inside your ACR
  }))
  default = [
    {
      source = "docker.io/library/nginx:latest"
      target = "nginx:latest"
    },
    {
      source = "docker.io/library/httpd:latest"
      target = "httpd:latest"
    }
  ]
}

# alerting email for the application insights
variable "alert_email" {
  description = "Email address to receive alerts from Application Insights."
  type        = string
  default     = "radhif2009@gmail.com"
}