terraform {
  required_version = ">= 1.8.0" # OpenTofu

  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }

  # État partagé et verrouillé : backend HTTP de GitLab (adresse et jeton
  # fournis à l'init, jamais dans le code) :
  #   tofu init -backend-config="address=https://gitlab.local/api/v4/projects/<id>/terraform/state/recette" \
  #             -backend-config="username=<utilisateur>" -backend-config="password=$GITLAB_TOKEN"
  backend "http" {}

  # Chiffrement natif de l'état par OpenTofu (la passphrase vient de TF_VAR_passphrase_etat)
  encryption {
    key_provider "pbkdf2" "cle" {
      passphrase = var.passphrase_etat
    }
    method "aes_gcm" "chiffrement" {
      keys = key_provider.pbkdf2.cle
    }
    state {
      method = method.aes_gcm.chiffrement
    }
  }
}
