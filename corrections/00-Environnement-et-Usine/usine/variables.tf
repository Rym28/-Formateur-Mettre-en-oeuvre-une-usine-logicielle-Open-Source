variable "region" {
  description = "Région du Learner Lab (us-east-1 ou us-west-2)"
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "Type des 2 instances : t3.large est le maximum autorisé par le Learner Lab (t3.xlarge refusé)"
  type        = string
  default     = "t3.large"
}

variable "cidr_admin" {
  description = "Adresse du formateur autorisée en SSH (ex. 203.0.113.10/32)"
  type        = string
}

variable "key_name" {
  description = "Paire de clés SSH du Learner Lab (labsuser.pem)"
  type        = string
  default     = "vockey"
}

variable "email_letsencrypt" {
  description = "Adresse de contact Let's Encrypt (facultative : vide = aucune)"
  type        = string
  default     = ""
}

variable "stagiaires" {
  description = "Identifiants des stagiaires (prénom en minuscules, sans accent) : comptes Jenkins"
  type        = list(string)
  default     = []
}
