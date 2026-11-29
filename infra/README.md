# infra（Terraform）

AWS 上に coffee-bean-log の本番環境を作る Terraform コード。構成・方針は [インフラ設計書](../docs/インフラ設計書.md) を参照。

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
terraform apply     # RDS の作成に約10分かかる。出力される instance_id・public_ip・app_url を控える
cd ..

# デプロイ（ビルド → 転送 → uv sync → alembic upgrade head → 再起動 → ヘルスチェック）
# -Seed を付けるとサンプルデータも入れる
powershell -ExecutionPolicy Bypass -File scripts\deploy.ps1 -Seed

# EC2 にログインしたいとき（22番ポートは開けていないため SSM 経由）
aws ssm start-session --target <instance_id>

# 作業が終わったら必ず削除する
cd infra
terraform destroy
```

### デプロイスクリプトのオプション

| オプション | 内容 |
|---|---|
| `-Seed` | サンプルデータ（`backend/scripts/seed.py`）も投入する |
| `-SkipBuild` | frontend のビルドを省略し、既存の `frontend/dist` を使う |
| `-IdentityFile <パス>` | SSH 秘密鍵（既定: `~/.ssh/coffee-bean-log`） |
| `-Region <リージョン>` | 既定: `ap-northeast-1` |

`terraform apply` 直後は EC2 の初回セットアップ（user_data）が終わっていないことがあるが、スクリプトが接続できるまで・セットアップが終わるまで待つ。
