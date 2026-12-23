variable "REPO" {
  default = "godzilla"
}

variable "TAG" {
  default = "dev"
}

group "default" {
  targets = ["service"]
}

target "service" {
  name     = service
  matrix   = { service = ["accounts", "chat", "gateway", "history", "presence"] }
  context  = "services/${service}"
  contexts = { proto = "proto" }
  tags     = ["${REPO}/${service}:${TAG}"]
}
