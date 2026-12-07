output "instance_id" {
  description = "EC2 managed web server instance ID"
  value       = aws_instance.web.id
}

output "public_ip" {
  description = "Public IPv4 address of the managed web server"
  value       = aws_instance.web.public_ip
}

output "private_ip" {
  description = "Private IPv4 address of the managed web server"
  value       = aws_instance.web.private_ip
}

output "public_dns" {
  description = "Public DNS hostname of the managed web server"
  value       = aws_instance.web.public_dns
}

output "website_url" {
  description = "URL to access the live website and monitoring dashboard"
  value       = "http://${aws_instance.web.public_ip}/"
}

output "nrpe_endpoint" {
  description = "NRPE agent endpoint on the managed web server"
  value       = "${aws_instance.web.public_ip}:5666"
}

output "ssh_command" {
  description = "Command to SSH into the managed web server from Control Node"
  value       = "ssh -i id_rsa ubuntu@${aws_instance.web.public_ip}"
}
