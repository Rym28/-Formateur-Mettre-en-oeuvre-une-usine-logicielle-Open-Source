output "ips" {
  description = "IP publiques des machines"
  value       = aws_instance.node[*].public_ip # [*] : toutes les machines
}
