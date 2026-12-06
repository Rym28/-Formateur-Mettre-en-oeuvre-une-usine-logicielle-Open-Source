# VPC par défaut du Learner Lab : pas de réseau à créer, rien à détruire en plus
data "aws_vpc" "defaut" {
  default = true
}

data "aws_subnets" "defaut" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.defaut.id]
  }
  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_security_group" "usine" {
  name        = "usine-mg7080"
  description = "Usine MG7080 : HTTPS public, SSH formateur"
  vpc_id      = data.aws_vpc.defaut.id

  ingress {
    description = "SSH du formateur"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.cidr_admin]
  }
  ingress {
    description = "HTTP : validation des certificats et redirection vers HTTPS"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "HTTPS : GitLab, registre, Jenkins, SonarQube"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Adresses fixes réservées AVANT les instances : les noms sslip.io (et donc les
# certificats Let's Encrypt) en dépendent, et restent valables après un arrêt.
resource "aws_eip" "gitlab" {
  domain = "vpc"
  tags   = { Name = "usine-gitlab" }
}

resource "aws_eip" "ci" {
  domain = "vpc"
  tags   = { Name = "usine-ci" }
}

locals {
  # 3.91.10.20 -> gitlab.3-91-10-20.sslip.io : un nom DNS public sans acheter de domaine
  ip_gitlab     = replace(aws_eip.gitlab.public_ip, ".", "-")
  ip_ci         = replace(aws_eip.ci.public_ip, ".", "-")
  gitlab_host   = "gitlab.${local.ip_gitlab}.sslip.io"
  registry_host = "registry.${local.ip_gitlab}.sslip.io"
  jenkins_host  = "jenkins.${local.ip_ci}.sslip.io"
  sonar_host    = "sonar.${local.ip_ci}.sslip.io"
}

resource "random_password" "gitlab_root" {
  length  = 24
  special = false
}

resource "random_password" "jenkins_admin" {
  length  = 20
  special = false
}

# SonarQube exige 12 caractères, majuscule, minuscule, chiffre et caractère spécial
resource "random_password" "sonar_admin" {
  length           = 20
  override_special = "-_"
  min_upper        = 1
  min_lower        = 1
  min_numeric      = 1
  min_special      = 1
}

resource "random_password" "stagiaire" {
  for_each = toset(var.stagiaires)
  length   = 14
  special  = false
}

resource "aws_instance" "gitlab" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = data.aws_subnets.defaut.ids[0]
  vpc_security_group_ids = [aws_security_group.usine.id]
  key_name               = var.key_name

  root_block_device {
    volume_size = 60
    volume_type = "gp3"
  }
  metadata_options {
    http_tokens = "required"
  }

  user_data = templatefile("${path.module}/user-data-gitlab.sh.tftpl", {
    compose_b64       = base64encode(file("${path.module}/gitlab/compose.yaml"))
    gitlab_host       = local.gitlab_host
    registry_host     = local.registry_host
    email_letsencrypt = var.email_letsencrypt
    root_password     = random_password.gitlab_root.result
  })
  user_data_replace_on_change = false

  tags = { Name = "usine-gitlab" }

  lifecycle {
    ignore_changes = [ami, user_data] # ne jamais recréer l'usine (dépôts, registre, comptes)
  }
}

resource "aws_instance" "ci" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = data.aws_subnets.defaut.ids[0]
  vpc_security_group_ids = [aws_security_group.usine.id]
  key_name               = var.key_name

  root_block_device {
    volume_size = 40
    volume_type = "gp3"
  }
  metadata_options {
    http_tokens = "required"
  }

  user_data = templatefile("${path.module}/user-data-ci.sh.tftpl", {
    compose_b64    = base64encode(file("${path.module}/ci/compose.yaml"))
    caddyfile_b64  = base64encode(file("${path.module}/ci/Caddyfile"))
    dockerfile_b64 = base64encode(file("${path.module}/ci/jenkins/Dockerfile"))
    plugins_b64    = base64encode(file("${path.module}/ci/jenkins/plugins.txt"))
    casc_b64 = base64encode(templatefile("${path.module}/ci/jenkins/casc.yaml.tftpl", {
      stagiaires = var.stagiaires
    }))
    stagiaires_env = join("\n", [for s in var.stagiaires : "JENKINS_PWD_${upper(s)}=${random_password.stagiaire[s].result}"])
    jenkins_host   = local.jenkins_host
    sonar_host     = local.sonar_host
    gitlab_host    = local.gitlab_host
    registry_host  = local.registry_host
    admin_password = random_password.jenkins_admin.result
    sonar_password = random_password.sonar_admin.result
  })
  user_data_replace_on_change = false

  tags = { Name = "usine-ci" }

  lifecycle {
    ignore_changes = [ami, user_data]
  }
}

resource "aws_eip_association" "gitlab" {
  instance_id   = aws_instance.gitlab.id
  allocation_id = aws_eip.gitlab.id
}

resource "aws_eip_association" "ci" {
  instance_id   = aws_instance.ci.id
  allocation_id = aws_eip.ci.id
}
