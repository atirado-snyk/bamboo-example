output "lb_ip_address" {
  value = google_compute_forwarding_rule.bamboo_fr.ip_address
}
