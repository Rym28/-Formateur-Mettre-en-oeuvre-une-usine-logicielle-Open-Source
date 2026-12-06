provider "aws" {
  region = var.region

  default_tags {
    tags = {
      projet        = "padel365"
      environnement = var.env
      centre_cout   = "CC-1042"
      gere_par      = "opentofu"
    }
  }
}

module "reseau" {
  source     = "./modules/vpc"
  nom        = "padel365-${var.env}"
  cidr       = "10.20.0.0/16"
  cidr_admin = var.cidr_admin
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_key_pair" "formation" {
  key_name   = "padel365-${var.env}"
  public_key = var.cle_ssh_publique
}

resource "aws_instance" "node" {
  count                  = var.nb_nodes
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = module.reseau.subnet_id
  vpc_security_group_ids = [module.reseau.security_group_id]
  key_name               = aws_key_pair.formation.key_name

  root_block_device {
    volume_size = 20
    encrypted   = true
  }

  tags = {
    Name = "padel365-${var.env}-${count.index + 1}"
  }
}
