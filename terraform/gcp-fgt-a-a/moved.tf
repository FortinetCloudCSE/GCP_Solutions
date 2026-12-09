moved {
  from = google_compute_disk.compute_disk["fgt1-logdisk"]
  to   = module.fortigates.google_compute_disk.log["fgt1_instance"]
}

moved {
  from = google_compute_disk.compute_disk["fgt2-logdisk"]
  to   = module.fortigates.google_compute_disk.log["fgt2_instance"]
}

moved {
  from = google_compute_instance.compute_instance["fgt1_instance"]
  to   = module.fortigates.google_compute_instance.fortigate["fgt1_instance"]
}

moved {
  from = google_compute_instance.compute_instance["fgt2_instance"]
  to   = module.fortigates.google_compute_instance.fortigate["fgt2_instance"]
}

moved {
  from = google_compute_instance_group.fgt-umigs["fgt1-umig"]
  to   = module.fortigates.google_compute_instance_group.fortigate["fgt1_instance"]
}

moved {
  from = google_compute_instance_group.fgt-umigs["fgt2-umig"]
  to   = module.fortigates.google_compute_instance_group.fortigate["fgt2_instance"]
}
