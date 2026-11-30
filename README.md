# coffee-bean-log

買ったコーヒー豆と、その豆を淹れた記録（抽出記録）を残す、**コーヒー豆の記録アプリ**です。
豆ごとの評価や淹れ方を記録しておき、「どの豆が好みか」「どう淹れるとおいしかったか」を振り返れるようにします。

## 画面

AWS（EC2 + RDS for MySQL）上に構築した環境で撮影したものです。

### 豆一覧

登録した豆を一覧で表示します。産地・焙煎度・評価で絞り込み、新しい順 / 評価順で並べ替えられます。

![豆一覧](docs/images/01-bean-list.png)

### 豆一覧（産地で絞り込み）

産地は部分一致で絞り込めます（「エチオピア」で「エチオピア イルガチェフェ」なども対象）。

![産地で絞り込んだ豆一覧](docs/images/02-bean-list-filter.png)

### 豆詳細

豆の情報と、その豆の抽出記録を新しい順に表示します。豆の量・湯量は g / ml のほか「杯」でも記録できます。

![豆詳細](docs/images/03-bean-detail.png)

### 豆の登録

焙煎度は8段階（ライト〜イタリアン）か、大まかな呼び方（浅煎り〜深煎り）から選べます。評価は飲んでからあとで付けることもできます。

![豆の登録](docs/images/04-bean-form.png)

### 抽出記録の追加

入力は「基本」と「詳細（任意・折りたたみ）」に分かれていて、コーヒーマシンで淹れる人は基本だけで記録できます。

![抽出記録の追加](docs/images/05-brew-record-form.png)

### 削除の確認

豆を削除するときは、その豆の抽出記録も一緒に消えることを確認ダイアログで伝えます。

![削除の確認ダイアログ](docs/images/06-delete-dialog.png)

## 主な機能

- **豆の管理**：一覧・登録・詳細・編集・削除。名前・購入店・産地・焙煎度・精製方法・購入日・内容量・価格・評価（★1〜5）・メモを記録
- **抽出記録**：豆ごとに登録・一覧・編集・削除。抽出日・抽出方法・ホット / アイス・豆の量・湯量・味のメモと、詳細（器具・挽き目・湯温・抽出時間）を記録
- **絞り込み**：産地（部分一致）・焙煎度（呼び方または8段階、複数選択可）・評価（★○ 以上）。組み合わせ可
- **並び替え**：新しい順 / 評価順（同じ評価は新しい順、未評価は最後）
- **入力チェック**：必須・文字数・数値の範囲を、画面と API の両方でチェックし、日本語でエラーを表示
- **レスポンシブ対応**：PC とスマートフォンの両方で使える

機能の一覧と詳細は [機能要件](docs/機能要件.md) を参照してください。

## 技術スタック

| 区分 | 技術 |
|------|------|
| フロントエンド | Vue 3.5 + TypeScript 6.0（Node.js 26 LTS / Vite 8 / Vue Router / Pinia） |
| バックエンド | Python 3.14 + FastAPI 0.165（uv / SQLAlchemy / Alembic） |
| データベース | MySQL 8.4 LTS（ローカルは Docker、本番は RDS for MySQL） |
| 本番環境 | AWS（EC2 1台 + RDS for MySQL） |
| インフラ構築 | Terraform 1.17 |
| テスト・コードチェック | pytest / ruff / mypy、Vitest / vue-tsc / oxlint / ESLint / Prettier |

バージョンの選定理由は [要件定義書](docs/要件定義書.md#61-バージョン) を参照してください。

## AWS 構成

```mermaid
flowchart LR
    PC["自分の PC<br>（ブラウザ）"]

    subgraph AWS["AWS（ap-northeast-1）"]
        SSM["SSM<br>Session Manager"]
        PS["SSM Parameter Store<br>（DB 接続情報）"]
        subgraph VPC["VPC"]
            subgraph PUB["public subnet"]
                subgraph EC2["EC2（Amazon Linux 2023）"]
                    NGINX["nginx<br>画面を配信"]
                    API["FastAPI"]
                end
            end
            subgraph PRI["private subnet"]
                RDS[("RDS for MySQL 8.4")]
            end
        end
    end

    PC -- "HTTP（自分の IP のみ）" --> NGINX
    NGINX -- "/api" --> API
    API --> RDS
    PC -- "デプロイ（SSH over SSM）" --> SSM --> EC2
    EC2 -. "起動時に取得" .-> PS
```

- アプリに認証がないため、画面にアクセスできるのは**自分のグローバル IP だけ**に限定しています
- SSH の22番ポートは開けず、EC2 へのログイン・ファイル転送は SSM Session Manager 経由で行います
- 課金を抑えるため常時稼働はせず、動作確認のときだけ `terraform apply` で構築し、終わったら `terraform destroy` で削除します

構成の詳細は [インフラ設計書](docs/インフラ設計書.md)、構築・デプロイの手順は [infra/README.md](infra/README.md) を参照してください。

## 工夫した点

- **コーヒーマシンで淹れる人でも手軽に記録できる**
  抽出記録の入力を「基本」と「詳細（任意・折りたたみ）」に分け、湯温・抽出時間などは詳細に置きました。豆の量・湯量は g / ml に加えて「杯（スプーン）」でも記録できます。
- **焙煎度の表記ゆれに対応**
  市販の豆は「中煎り」としか書いていないことが多いため、8段階が分からないときは大まかな呼び方だけでも登録できるようにしました。8段階を選ぶと呼び方も自動で記録されるので、「中煎り」で絞り込めば両方の豆が表示されます。
- **入力チェックを3か所で**
  画面（Vue）と API（Pydantic）で同じ範囲をチェックし、DB にも CHECK 制約を付けて、不正な値が保存されないようにしました。
- **費用と安全性を両立したインフラ**
  NAT Gateway・ロードバランサーなど時間課金の高いリソースを使わず、Arm インスタンス（t4g / db.t4g）を選び、使うときだけ構築する運用にしました（1回 1〜2時間で約 0.1 USD）。DB のパスワードは Terraform で生成して Parameter Store（暗号化）経由で EC2 に渡し、コードにも Git にも書いていません。
- **デプロイをスクリプト1本に**
  `scripts/deploy.ps1` で、ビルド → SSH over SSM での転送 → 依存のインストール → マイグレーション → 再起動 → ヘルスチェックまでを自動で行います。
- **テストと静的チェック**
  バックエンドは pytest・ruff・mypy（strict）、フロントエンドは Vitest・vue-tsc・oxlint / ESLint でチェックしています。

## ドキュメント

| ドキュメント | 内容 |
|------|------|
| [要件定義書](docs/要件定義書.md) | 概要・スコープ・技術スタック・決定事項（中央ドキュメント） |
| [機能要件](docs/機能要件.md) | ユースケース図、機能一覧、入力項目・絞り込み・並び替えのルール |
| [画面設計書](docs/画面設計書.md) | 画面一覧、画面遷移図、ワイヤーフレーム |
| [データ設計書](docs/データ設計書.md) | ER 図、テーブル定義、選択肢の保存値 |
| [非機能要件](docs/非機能要件.md) | 性能・対応環境・セキュリティ・運用などの要件 |
| [インフラ設計書](docs/インフラ設計書.md) | AWS の構成図、リソース、デプロイ手順、費用の目安 |
| [backend/README.md](backend/README.md) | バックエンドのセットアップ、API 一覧、テスト |
| [frontend/README.md](frontend/README.md) | フロントエンドのセットアップ、テスト、ディレクトリ構成 |
| [infra/README.md](infra/README.md) | Terraform での構築・デプロイ・削除の手順 |

## 開発環境での起動

uv・Node.js 26 LTS・Docker が必要です。

### 1. DB（MySQL）の準備

```bash
# 接続情報のファイルを作り、パスワードを自分で決めた値に変える（どちらも Git には含めない）
cp .env.example .env
cp backend/.env.example backend/.env

# MySQL を起動（リポジトリ直下で実行）
docker compose up -d
```

### 2. バックエンド

```bash
cd backend
uv sync
uv run alembic upgrade head        # テーブルを作成
uv run python -m scripts.seed      # （任意）サンプルデータを投入
uv run fastapi dev app/main.py
```

http://127.0.0.1:8000/api/health で `{"status":"ok"}` が返れば起動できています。詳しくは [backend/README.md](backend/README.md) を参照してください。

### 3. フロントエンド

```bash
cd frontend
npm install
npm run dev
```

http://localhost:5173 で画面が開きます。`/api` はバックエンドに転送されます。詳しくは [frontend/README.md](frontend/README.md) を参照してください。

## 開発ワークフロー

`main` への直接コミットは禁止です。変更は **Issue を立て → ブランチを切り → PR 経由でマージ** します。
詳細は [CLAUDE.md](CLAUDE.md) を参照してください。
