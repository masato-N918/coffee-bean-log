provider "aws" {
  region = var.region

  # 全リソースに共通のタグを付ける（コンソールで消し忘れを探しやすくするため）
  default_tags {
    tags = {
      Project   = var.project
      ManagedBy = "terraform"
    }
  }
}
