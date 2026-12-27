set working-directory := '..'

[doc('Create or update the cluster, then fetch its credentials')]
setup:
    tofu -chdir=terraform init
    tofu -chdir=terraform apply
    eval "$(tofu -chdir=terraform output -raw get_credentials)"

[doc('Build, push and deploy the current commit')]
deploy:
    @scripts/gke-deploy.sh

[doc('Delete the DNS records, then destroy the cluster, data included')]
teardown:
    @scripts/gke-teardown.sh
