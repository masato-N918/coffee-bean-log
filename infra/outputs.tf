output "instance_id" {
  description = "EC2 のインスタンス ID（SSM でのログイン・SCP の宛先に使う）"
  value       = aws_instance.app.id
}

output "public_ip" {
  description = "EC2 のパブリック IP"
  value       = aws_instance.app.public_ip
}

output "app_url" {
  description = "アプリの URL"
  value       = "http://${aws_instance.app.public_ip}/"
}
