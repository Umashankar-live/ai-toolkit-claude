# State bucket is created once (versioned, encrypted, public access blocked) outside this stack.
# One key per environment: <PROJECT>/<env>/terraform.tfstate.
terraform {
  backend "s3" {
    bucket       = "<TF_STATE_BUCKET>"
    key          = "<PROJECT>/dev/terraform.tfstate"
    region       = "<AWS_REGION>"
    encrypt      = true
    use_lockfile = true
  }
}
