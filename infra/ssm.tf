# DB の接続文字列（パスワードを含む）を暗号化して保存する。EC2 は起動時にこれを取得する。
# 形式は backend/app/config.py の DATABASE_URL と同じ
resource "aws_ssm_parameter" "database_url" {
  name        = "/${var.project}/database_url"
  description = "DATABASE_URL for the FastAPI backend"
  type        = "SecureString"
  value       = "mysql+pymysql://${var.db_username}:${random_password.db.result}@${aws_db_instance.main.address}:${aws_db_instance.main.port}/${var.db_name}?charset=utf8mb4"
}
