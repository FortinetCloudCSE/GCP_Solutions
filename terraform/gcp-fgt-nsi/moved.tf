moved {
  from = google_compute_instance.fortigate_instances
  to   = module.fortigates.google_compute_instance.fortigate
}

moved {
  from = google_compute_instance_group.fortigate_uig
  to   = module.fortigates.google_compute_instance_group.fortigate
}
