# ==============================================================================
# usine-supervision : Prometheus + Grafana derrière Caddy (HTTPS Let's Encrypt)
# Module SÉPARÉ de ../usine (état distinct) : apply ou destroy ici ne peut ni
# modifier ni recréer usine-gitlab et usine-ci, seulement lues (adresses IP).
# L'état local contient des mots de passe : ne jamais le versionner.
# ==============================================================================
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws    = { source = "hashicorp/aws", version = "~> 5.0" }
    random = { source = "hashicorp/random", version = "~> 3.6" }
  }
}

provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = {
      projet   = "formation-mg7080"
      role     = "usine-supervision"
      gere_par = "opentofu"
    }
  }
}
