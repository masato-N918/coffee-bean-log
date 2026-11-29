<#
.SYNOPSIS
  coffee-bean-log を AWS の EC2 にデプロイする。

.DESCRIPTION
  terraform apply の後に実行する。次の順に処理する。
    1. terraform output から EC2 のインスタンス ID を取得
    2. frontend をビルド（npm run build）
    3. frontend/dist と backend を tar.gz に固める（.venv・.env・キャッシュ・テストは除く）
    4. SSH over SSM（22番ポートは使わない）で EC2 に転送
    5. EC2 上で scripts/deploy-remote.sh を実行（配置・uv sync・alembic upgrade head・再起動・ヘルスチェック）

  Windows PowerShell 5.1 で日本語を正しく読めるよう、このファイルは UTF-8（BOM 付き）で保存する。

.PARAMETER Seed
  サンプルデータ（backend/scripts/seed.py）も投入する。

.PARAMETER SkipBuild
  frontend のビルドを省略し、既存の frontend/dist を使う。

.PARAMETER IdentityFile
  SSH 秘密鍵のパス。terraform.tfvars の ssh_public_key_path に対応する秘密鍵を指定する。

.PARAMETER Region
  AWS のリージョン。

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\deploy.ps1 -Seed
#>
[CmdletBinding()]
param(
  [switch]$Seed,
  [switch]$SkipBuild,
  [string]$IdentityFile = (Join-Path $HOME '.ssh\coffee-bean-log'),
  [string]$Region = 'ap-northeast-1'
)

$ErrorActionPreference = 'Stop'
# EC2 から返ってくる日本語のメッセージを文字化けさせない
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$RepoRoot = Split-Path -Parent $PSScriptRoot
$InfraDir = Join-Path $RepoRoot 'infra'
$FrontendDir = Join-Path $RepoRoot 'frontend'
$BackendDir = Join-Path $RepoRoot 'backend'
$RemoteUploadDir = '/tmp/coffee-bean-log-deploy'
# Git for Windows の tar ではなく Windows 標準の tar（bsdtar）を使う
$Tar = Join-Path $env:SystemRoot 'System32\tar.exe'

function Write-Step([string]$Message) {
  Write-Host "==> $Message" -ForegroundColor Cyan
}

# 外部コマンドを実行し、失敗したら止める
function Invoke-Checked([string]$Step, [scriptblock]$Command) {
  & $Command
  if ($LASTEXITCODE -ne 0) {
    throw "$Step に失敗しました（終了コード $LASTEXITCODE）"
  }
}

if (-not (Test-Path $IdentityFile)) {
  throw "SSH 秘密鍵が見つかりません: $IdentityFile（-IdentityFile で指定してください）"
}

# --- 1. インスタンス ID ------------------------------------------------------
Write-Step 'EC2 のインスタンス ID を取得'
$InstanceId = (& terraform "-chdir=$InfraDir" output -raw instance_id)
if ($LASTEXITCODE -ne 0 -or -not $InstanceId) {
  throw 'インスタンス ID を取得できませんでした。infra で terraform apply 済みか確認してください'
}
Write-Host "    $InstanceId"

$Target = "ec2-user@$InstanceId"
$SshOptions = @(
  '-i', $IdentityFile,
  '-o', "ProxyCommand=aws ssm start-session --target %h --document-name AWS-StartSSHSession --parameters portNumber=%p --region $Region",
  # インスタンスは毎回作り直すため、初めての接続先の鍵は自動で登録する
  '-o', 'StrictHostKeyChecking=accept-new'
)

# --- 2. ビルド ---------------------------------------------------------------
if ($SkipBuild) {
  Write-Step 'frontend のビルドを省略'
} else {
  Write-Step 'frontend をビルド（npm run build）'
  Push-Location $FrontendDir
  try {
    Invoke-Checked 'frontend のビルド' { npm run build }
  } finally {
    Pop-Location
  }
}
$DistDir = Join-Path $FrontendDir 'dist'
if (-not (Test-Path (Join-Path $DistDir 'index.html'))) {
  throw "frontend/dist/index.html がありません。ビルドしてください"
}

# --- 3. 固める ---------------------------------------------------------------
Write-Step 'frontend/dist と backend を tar.gz に固める'
$WorkDir = Join-Path ([System.IO.Path]::GetTempPath()) ("coffee-bean-log-deploy-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $WorkDir | Out-Null
try {
  $FrontendArchive = Join-Path $WorkDir 'frontend.tar.gz'
  $BackendArchive = Join-Path $WorkDir 'backend.tar.gz'
  Invoke-Checked 'frontend の圧縮' { & $Tar -czf $FrontendArchive -C $DistDir . }
  Invoke-Checked 'backend の圧縮' {
    & $Tar -czf $BackendArchive `
      --exclude=.venv --exclude=.env --exclude=__pycache__ `
      --exclude=.pytest_cache --exclude=.mypy_cache --exclude=.ruff_cache --exclude=tests `
      -C $BackendDir .
  }

  # --- 4. 転送 -----------------------------------------------------------------
  # 起動直後は SSM エージェントの登録が終わっておらず、つながらないことがあるため待つ
  Write-Step 'EC2 への接続を待つ（SSH over SSM）'
  $Connected = $false
  for ($i = 1; $i -le 30; $i++) {
    # 失敗を想定した試行なので、エラー出力では止めない
    $ErrorActionPreference = 'Continue'
    & ssh @SshOptions -o ConnectTimeout=15 $Target 'true' 2>$null
    $ExitCode = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($ExitCode -eq 0) {
      $Connected = $true
      break
    }
    Write-Host "    まだ接続できません（$i/30）。10秒後に再試行します"
    Start-Sleep -Seconds 10
  }
  if (-not $Connected) {
    throw 'EC2 に接続できませんでした。AWS CLI・Session Manager プラグイン・秘密鍵を確認してください'
  }

  Write-Step '初回起動時のセットアップ（user_data）の完了を待つ'
  Invoke-Checked 'user_data の実行（EC2 上の /var/log/cloud-init-output.log を確認してください）' {
    & ssh @SshOptions $Target 'cloud-init status --wait'
  }

  Write-Step 'EC2 に転送'
  Invoke-Checked '転送先の作成' { & ssh @SshOptions $Target "rm -rf $RemoteUploadDir && mkdir -p $RemoteUploadDir" }
  $RemoteScript = Join-Path $PSScriptRoot 'deploy-remote.sh'
  Invoke-Checked '転送' {
    & scp @SshOptions $FrontendArchive $BackendArchive $RemoteScript "${Target}:$RemoteUploadDir/"
  }

  # --- 5. EC2 上でセットアップ ---------------------------------------------------
  Write-Step 'EC2 上でデプロイ処理を実行'
  $RemoteArgs = ''
  if ($Seed) { $RemoteArgs = '--seed' }
  Invoke-Checked 'EC2 上のデプロイ処理' {
    & ssh @SshOptions $Target "bash $RemoteUploadDir/deploy-remote.sh $RemoteArgs"
  }
} finally {
  Remove-Item -Recurse -Force $WorkDir
}

$PublicIp = (& terraform "-chdir=$InfraDir" output -raw public_ip)
Write-Host ''
Write-Host "デプロイが完了しました: http://$PublicIp/" -ForegroundColor Green
