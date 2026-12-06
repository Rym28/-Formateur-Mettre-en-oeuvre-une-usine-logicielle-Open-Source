variable "nb_nodes" {
  description = "Nombre de machines (1 à 3)"
  type        = number
  default     = 1
  validation {
    condition     = var.nb_nodes >= 1 && var.nb_nodes <= 3
    error_message = "nb_nodes doit être compris entre 1 et 3."
  }
}

variable "instance_type" {
  description = "Type des machines"
  type        = string
  default     = "t3.small"
}
