terraform {
  backend "s3" {
    bucket       = "cloudguard-remote-state-617619405877"
    key          = "dev/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true
  }
}

