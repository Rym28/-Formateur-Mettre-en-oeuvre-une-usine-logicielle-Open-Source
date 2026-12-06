output "urls" {
  description = "Adresses à donner aux stagiaires"
  value = {
    gitlab    = "https://${local.gitlab_host}"
    registre  = local.registry_host
    jenkins   = "https://${local.jenkins_host}"
    sonarqube = "https://${local.sonar_host}"
  }
}

output "ssh" {
  description = "Connexion du formateur (clé labsuser.pem)"
  value = {
    gitlab = "ssh -i labsuser.pem ubuntu@${aws_eip.gitlab.public_ip}"
    ci     = "ssh -i labsuser.pem ubuntu@${aws_eip.ci.public_ip}"
  }
}

output "mot_de_passe_root_gitlab" {
  value     = random_password.gitlab_root.result
  sensitive = true
}

output "mot_de_passe_admin_jenkins" {
  value     = random_password.jenkins_admin.result
  sensitive = true
}

output "mot_de_passe_admin_sonarqube" {
  value     = random_password.sonar_admin.result
  sensitive = true
}

output "comptes_jenkins" {
  description = "Identifiant -> mot de passe Jenkins de chaque stagiaire"
  value       = { for s in var.stagiaires : s => random_password.stagiaire[s].result }
  sensitive   = true
}

output "usine_env" {
  description = "Contenu de labs/00-Installation-Cluster-CloudShell/usine.env, téléchargé par les stagiaires"
  value       = <<-EOT
    # Adresses de l'usine (aucun mot de passe ici)
    export GITLAB_URL='https://${local.gitlab_host}'
    export REGISTRE='${local.registry_host}'
    export JENKINS_URL='https://${local.jenkins_host}'
    export SONAR_URL='https://${local.sonar_host}'
  EOT
}
