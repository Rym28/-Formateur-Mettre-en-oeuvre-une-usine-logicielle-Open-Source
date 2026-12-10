variable "region" {
  description = "Région AWS"
  type        = string
  default     = "us-east-1"
}

variable "env" {
  description = "Environnement : dev, recette ou prod"
  type        = string
  validation {
    condition     = contains(["dev", "recette", "prod"], var.env)
    error_message = "env doit valoir dev, recette ou prod."
  }
}

variable "cle_ssh_publique" {
  description = "Clé publique SSH déposée sur les machines (utilisateur ubuntu)"
  type        = string
}

variable "cidr_admin" {
  description = "Plage autorisée en SSH"
  type        = string
}

variable "passphrase_etat" {
  description = "Passphrase de chiffrement de l'état (16 caractères minimum)"
  type        = string
  sensitive   = true
}

# nb_nodes et instance_type : à déclarer
