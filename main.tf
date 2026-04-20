# --- Provider Configuration ---
provider "google" {
  project = var.project_id
  region  = var.region
}

# --- Bamboo Infrastructure Module ---
module "bamboo_stack" {
  source = "./modules/bamboo_server"

  instance_name = "antonio-bamboo-sample"
  machine_type  = "e2-standard-8"
  zone          = "australia-southeast1-c"
  owner_label   = "antonio"
  vpc_name      = "bamboo-network"
  subnet_cidr   = "10.0.0.0/24"
}

# --- Project Variables ---
variable "project_id" {
  description = "The GCP Project ID"
  type        = string
}

variable "region" {
  default = "australia-southeast1"
  type    = string
}

# --- Output the URL for convenience ---
output "bamboo_url" {
  value = "http://${module.bamboo_stack.lb_ip_address}"
}
