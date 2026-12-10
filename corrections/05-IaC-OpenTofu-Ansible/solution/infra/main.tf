provider "aws" {
  region = var.region

  default_tags { # étiquettes posées sur TOUTES les ressources
    tags = {
      projet        = "padel365" # le nom du projet
      environnement = var.env    # la variable env : dev, recette ou prod
      centre_cout   = "CC-1042"  # le centre de coût qui paie
      gere_par      = "opentofu" # qui a créé la ressource
    }
  }
}

module "reseau" {
  source     = "./modules/vpc"       # le dossier du module
  nom        = "padel365-${var.env}" # entrée nom : padel365-dev
  cidr       = "10.20.0.0/16"        # entrée cidr : la plage d'adresses du réseau
  cidr_admin = var.cidr_admin        # entrée cidr_admin : la seule adresse autorisée en SSH
}

# L'image Ubuntu existe déjà chez AWS : on la LIT (data), on ne la crée pas
data "aws_ami" "ubuntu" {
  most_recent = true             # s'il y en a plusieurs : la plus récente
  owners      = ["099720109477"] # publiée par ce compte AWS : Canonical, l'éditeur d'Ubuntu

  filter {                                                                   # ne garder que les images…
    name   = "name"                                                          # … dont le nom…
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"] # … correspond à ce motif
  }
}

# La paire de clés SSH n'existe pas encore : on la CRÉE (resource)
resource "aws_key_pair" "formation" {
  key_name   = "padel365-${var.env}" # son nom dans AWS : padel365-dev
  public_key = var.cle_ssh_publique  # la clé publique, fournie par preparer.sh
}

resource "aws_instance" "node" {
  count                  = var.nb_nodes                      # le nombre de machines : la variable nb_nodes
  ami                    = data.aws_ami.ubuntu.id            # l'image Ubuntu lue plus haut
  instance_type          = var.instance_type                 # la variable instance_type
  subnet_id              = module.reseau.subnet_id           # le sous-réseau, sortie du module
  vpc_security_group_ids = [module.reseau.security_group_id] # le pare-feu du module (une liste : crochets)
  key_name               = aws_key_pair.formation.key_name   # le nom de la paire de clés ci-dessus

  root_block_device {  # le disque de la machine
    volume_size = 20   # 20 Go
    encrypted   = true # chiffré
  }

  tags = {
    Name = "padel365-${var.env}-${count.index + 1}" # padel365-dev-1, padel365-dev-2
  }
}
