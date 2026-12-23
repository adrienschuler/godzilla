output "registry_url" {
  value = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.godzilla.repository_id}"
}

output "kube_context" {
  value = "gke_${var.project_id}_${var.zone}_${google_container_cluster.primary.name}"
}

output "get_credentials" {
  value = "gcloud container clusters get-credentials ${google_container_cluster.primary.name} --zone ${var.zone} --project ${var.project_id}"
}
