# infra（Terraform）

AWS 上に coffee-bean-log の本番環境を作る Terraform コード。構成・方針は [インフラ設計書](../docs/インフラ設計書.md) を参照。

> 現在はネットワークと EC2 まで。RDS・Parameter Store は今後追加する。

## 注意

- `terraform apply` すると**課金が発生する**。動作確認・スクリーンショット撮影が終わったら必ず `terraform destroy` で削除する
- `terraform.tfvars`・`*.tfstate` は Git に含めない（`.gitignore` 済み）

## 事前準備

1. AWS CLI v2 と Session Manager プラグインをインストールし、AWS の認証を済ませる
2. SSH 鍵を作成する

   ```powershell
   ssh-keygen -t ed25519 -f $HOME\.ssh\coffee-bean-log
   ```

3. `terraform.tfvars.example` を `terraform.tfvars` にコピーし、自分のグローバル IP などを書く

## 使い方

```powershell
cd infra
terraform init
terraform plan
terraform apply     # 出力される instance_id・public_ip・app_url を控える

# EC2 にログイン（22番ポートは開けていないため SSM 経由）
aws ssm start-session --target <instance_id>

# 作業が終わったら必ず削除する
terraform destroy
```
