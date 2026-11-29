variable "region" {
  description = "AWS のリージョン"
  type        = string
  default     = "ap-northeast-1"
}

variable "project" {
  description = "プロジェクト名（リソース名・タグに使う）"
  type        = string
  default     = "coffee-bean-log"
}

variable "my_ip" {
  description = "画面にアクセスを許可する自分のグローバル IP（CIDR 形式。例: 203.0.113.10/32）"
  type        = string

  validation {
    condition     = can(cidrhost(var.my_ip, 0)) && endswith(var.my_ip, "/32")
    error_message = "my_ip は /32 付きの IPv4 アドレスで指定してください（例: 203.0.113.10/32）。"
  }
}

variable "ssh_public_key_path" {
  description = "EC2 に登録する SSH 公開鍵のパス（SSH over SSM で使う）"
  type        = string
}

variable "instance_type" {
  description = "EC2 のインスタンスタイプ（Arm）"
  type        = string
  default     = "t4g.micro"
}

variable "db_instance_class" {
  description = "RDS のインスタンスクラス（Arm）"
  type        = string
  default     = "db.t4g.micro"
}

variable "db_name" {
  description = "RDS に作成するデータベース名"
  type        = string
  default     = "coffee_bean_log"
}

variable "db_username" {
  description = "RDS のマスターユーザー名（アプリもこのユーザーで接続する）"
  type        = string
  default     = "app"
}
