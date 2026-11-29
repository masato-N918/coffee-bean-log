output "instance_id" {
  description = "EC2 のインスタンス ID（SSM でのログイン・SCP の宛先に使う）"
  value       = aws_instance.app.id
}

output "public_ip" {
  description = "EC2 のパブリック IP"
  value       = aws_instance.app.public_ip
}

output "db_endpoint" {
  description = "RDS の接続先（VPC 内からのみ接続できる）"
  value       = aws_db_instance.main.endpoint
}

output "app_url" {
  description = "アプリの URL"
  value       = "http://${aws_instance.app.public_ip}/"
}
