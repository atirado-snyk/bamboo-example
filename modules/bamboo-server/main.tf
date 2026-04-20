resource "google_compute_network" "vpc" {
  name                    = var.vpc_name
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "subnet" {
  name          = "${var.vpc_name}-subnet"
  ip_cidr_range = var.subnet_cidr
  region        = join("-", slice(split("-", var.zone), 0, 2))
  network       = google_compute_network.vpc.id
}

resource "google_compute_router" "router" {
  name    = "${var.vpc_name}-router"
  region  = google_compute_subnetwork.subnet.region
  network = google_compute_network.vpc.id
}

resource "google_compute_router_nat" "nat" {
  name                               = "${var.vpc_name}-nat"
  router                             = google_compute_router.router.name
  region                             = google_compute_router.router.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"
}

resource "google_compute_instance" "bamboo" {
  name         = var.instance_name
  machine_type = var.machine_type
  zone         = var.zone
  tags         = ["snyk-cx-se-demo-vm-1", "http-server", "https-server"]
  labels       = { owner = var.owner_label }

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
      size  = 50
    }
  }

  network_interface {
    network    = google_compute_network.vpc.id
    subnetwork = google_compute_subnetwork.subnet.id
  }

  metadata_startup_script = "sudo apt-get update && sudo apt-get install -y openjdk-21-jdk"
}

resource "google_compute_firewall" "allow_ssh_iap" {
  name    = "${var.instance_name}-ssh-iap"
  network = google_compute_network.vpc.id
  allow { protocol = "tcp"; ports = ["22"] }
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["snyk-cx-se-demo-vm-1"]
}

resource "google_compute_firewall" "allow_lb_hc" {
  name    = "${var.instance_name}-lb-hc"
  network = google_compute_network.vpc.id
  allow { protocol = "tcp"; ports = ["8085"] }
  source_ranges = ["35.191.0.0/16", "130.211.0.0/22"]
  target_tags   = ["snyk-cx-se-demo-vm-1"]
}

resource "google_compute_instance_group" "bamboo_ig" {
  name = "${var.instance_name}-ig"
  zone = var.zone
  instances = [google_compute_instance.bamboo.self_link]
  named_port { name = "http"; port = 8085 }
}

resource "google_compute_health_check" "bamboo_hc" {
  name = "${var.instance_name}-tcp-hc"
  tcp_health_check { port = 8085 }
}

resource "google_compute_backend_service" "bamboo_backend" {
  name                  = "${var.instance_name}-backend"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  health_checks         = [google_compute_health_check.bamboo_hc.id]
  backend { group = google_compute_instance_group.bamboo_ig.self_link }
}

resource "google_compute_url_map" "bamboo_url_map" {
  name            = "${var.instance_name}-url-map"
  default_service = google_compute_backend_service.bamboo_backend.id
}

resource "google_compute_target_http_proxy" "bamboo_proxy" {
  name    = "${var.instance_name}-http-proxy"
  url_map = google_compute_url_map.bamboo_url_map.id
}

resource "google_compute_forwarding_rule" "bamboo_fr" {
  name                  = "${var.instance_name}-fwd-rule"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  port_range            = "80"
  target                = google_compute_target_http_proxy.bamboo_proxy.id
}
