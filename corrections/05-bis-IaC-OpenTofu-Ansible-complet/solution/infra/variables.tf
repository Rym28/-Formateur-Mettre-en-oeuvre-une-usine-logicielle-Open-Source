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

variable "nb_nodes" {
  description = "Nombre de machines (1 à 3)"
  type        = number # un nombre
  default     = 1
  validation { # contrainte fournie : refuser moins de 1 ou plus de 3
    condition     = var.nb_nodes >= 1 && var.nb_nodes <= 3
    error_message = "nb_nodes doit être compris entre 1 et 3."
  }
}

variable "instance_type" {
  description = "Type des machines"
  type        = string     # un texte
  default     = "t3.small" # la taille t3.small
}
