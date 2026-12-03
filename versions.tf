terraform {
  required_version = ">= 1.10"

  required_providers {
    exoscale = {
      source  = "exoscale/exoscale"
      version = "~> 0.70"
    }
  }
}

# Credentials come from the environment, never from files in this repo:
#   EXOSCALE_API_KEY / EXOSCALE_API_SECRET (see .envrc.example)
provider "exoscale" {}
