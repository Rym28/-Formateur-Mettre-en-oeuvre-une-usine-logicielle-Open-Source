variable "cidr_admin" {
  description = "Adresse du formateur autorisée en SSH (ex. 203.0.113.10/32)"
  type        = string
}

variable "instance_type" {
  type    = string
  default = "t3.medium"
}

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

# Usine existante : lecture seule
data "aws_eip" "gitlab" {
  tags = { Name = "usine-gitlab" }
}

data "aws_eip" "ci" {
  tags = { Name = "usine-ci" }
}

resource "aws_eip" "supervision" {
  domain = "vpc"
  tags   = { Name = "usine-supervision" }
}

locals {
  ip              = replace(aws_eip.supervision.public_ip, ".", "-")
  grafana_host    = "grafana.${local.ip}.sslip.io"
  prometheus_host = "prometheus.${local.ip}.sslip.io"
  ip_gitlab       = replace(data.aws_eip.gitlab.public_ip, ".", "-")
  ip_ci           = replace(data.aws_eip.ci.public_ip, ".", "-")
}

resource "random_password" "grafana" {
  length  = 20
  special = false
}

resource "random_password" "prometheus" {
  length  = 20
  special = false
}

resource "aws_security_group" "supervision" {
  name        = "usine-supervision"
  description = "Supervision MG7080 : HTTPS public, SSH formateur"
  vpc_id      = data.aws_vpc.defaut.id

  dynamic "ingress" {
    for_each = { 22 = var.cidr_admin, 80 = "0.0.0.0/0", 443 = "0.0.0.0/0" }
    content {
      from_port   = ingress.key
      to_port     = ingress.key
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "supervision" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = data.aws_subnets.defaut.ids[0]
  vpc_security_group_ids = [aws_security_group.supervision.id]
  key_name               = "vockey"

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
  }
  metadata_options {
    http_tokens = "required"
  }

  user_data = templatefile("${path.module}/user-data.sh.tftpl", {
    compose_b64 = base64encode(file("${path.module}/supervision/compose.yaml"))
    prometheus_b64 = base64encode(templatefile("${path.module}/supervision/prometheus.yml.tftpl", {
      gitlab  = "https://gitlab.${local.ip_gitlab}.sslip.io/users/sign_in"
      jenkins = "https://jenkins.${local.ip_ci}.sslip.io/login"
      sonar   = "https://sonar.${local.ip_ci}.sslip.io/api/system/status"
    }))
    datasource_b64      = base64encode(file("${path.module}/supervision/datasource.yaml"))
    provider_b64        = base64encode(file("${path.module}/supervision/provider.yaml"))
    dashboard_b64       = base64gzip(file("${path.module}/supervision/usine.json"))
    campus_b64          = base64gzip(file("${path.module}/supervision/campus.json"))
    grafana_host        = local.grafana_host
    prometheus_host     = local.prometheus_host
    grafana_password    = random_password.grafana.result
    prometheus_password = random_password.prometheus.result
  })

  tags = { Name = "usine-supervision" }

  lifecycle {
    ignore_changes = [ami, user_data]
  }
}

resource "aws_eip_association" "supervision" {
  instance_id   = aws_instance.supervision.id
  allocation_id = aws_eip.supervision.id
}

output "urls" {
  value = {
    grafana    = "https://${local.grafana_host}"
    prometheus = "https://${local.prometheus_host}"
  }
}

output "ssh" {
  value = "ssh -i labsuser.pem ubuntu@${aws_eip.supervision.public_ip}"
}

output "mot_de_passe_grafana" {
  value     = random_password.grafana.result
  sensitive = true
}

output "mot_de_passe_prometheus" {
  value     = random_password.prometheus.result
  sensitive = true
}
