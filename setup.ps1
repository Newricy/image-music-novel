# =============================================
#  自動セットアップスクリプト (Windows版)
#  GitHub リポジトリ作成 → Netlify 連携 → 公開
# =============================================

$ErrorActionPreference = "Stop"

function Write-Step  { param($msg) Write-Host "`n▶ $msg" -ForegroundColor Cyan }
function Write-Ok    { param($msg) Write-Host "✔ $msg" -ForegroundColor Green }
function Write-Warn  { param($msg) Write-Host "⚠ $msg" -ForegroundColor Yellow }
function Write-Fail  { param($msg) Write-Host "✖ $msg" -ForegroundColor Red; exit 1 }

Write-Host ""
Write-Host "  ┌──────────────────────────────────────────┐" -ForegroundColor White
Write-Host "  │   絵から生まれる音楽と物語 — 自動セットアップ  │" -ForegroundColor White
Write-Host "  └──────────────────────────────────────────┘" -ForegroundColor White
Write-Host ""

# ─────────────────────────────────────────────
# 0. 必要ツールの確認
# ─────────────────────────────────────────────
Write-Step "必要なツールを確認しています..."

foreach ($tool in @("git", "gh", "netlify")) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        Write-Fail "$tool がインストールされていません。最初からやり直してください。"
    }
    Write-Ok $tool
}

# ─────────────────────────────────────────────
# 1. 設定の入力
# ─────────────────────────────────────────────
Write-Step "設定を入力してください"

$defaultRepo = "image-music-novel"
$repoInput = Read-Host "  GitHubリポジトリ名 (Enter = $defaultRepo)"
$repoName = if ($repoInput) { $repoInput } else { $defaultRepo }

$siteInput = Read-Host "  Netlifyサイト名   (Enter = $repoName)"
$siteName = if ($siteInput) { $siteInput } else { $repoName }

$privateInput = Read-Host "  リポジトリをPrivateにしますか？ [y/N]"
$isPrivate = $privateInput -eq "y"

Write-Host ""
$apiKey = Read-Host "  Anthropic APIキー (sk-ant-...)"

if (-not $apiKey) { Write-Fail "APIキーが入力されていません" }

Write-Host ""
Write-Host "  設定確認:" -ForegroundColor White
Write-Host "  ├── GitHubリポジトリ : $repoName"
Write-Host "  ├── Netlifyサイト名  : $siteName"
Write-Host "  ├── 公開設定         : $(if ($isPrivate) { 'Private' } else { 'Public' })"
Write-Host "  └── APIキー          : $($apiKey.Substring(0, [Math]::Min(12, $apiKey.Length)))..."
Write-Host ""

$confirm = Read-Host "  この設定で続行しますか？ [Y/n]"
if ($confirm -eq "n") { Write-Warn "セットアップをキャンセルしました"; exit 0 }

# ─────────────────────────────────────────────
# 2. GitHub 認証確認
# ─────────────────────────────────────────────
Write-Step "GitHub の認証状態を確認しています..."

$ghStatus = gh auth status 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Warn "GitHubにログインしていません。ブラウザが開きます..."
    gh auth login
}
$ghUser = gh api user --jq .login
Write-Ok "GitHub 認証済み ($ghUser)"

# ─────────────────────────────────────────────
# 3. Netlify 認証確認
# ─────────────────────────────────────────────
Write-Step "Netlify の認証状態を確認しています..."

$netlifyStatus = netlify status 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Warn "Netlifyにログインしていません。ブラウザが開きます..."
    netlify login
}
Write-Ok "Netlify 認証済み"

# ─────────────────────────────────────────────
# 4. Git 初期化 & GitHub リポジトリ作成
# ─────────────────────────────────────────────
Write-Step "GitHubリポジトリを作成しています..."

Set-Location $PSScriptRoot

# .gitignore 作成
@"
node_modules/
.netlify/
.env
.env.local
*.log
.DS_Store
"@ | Set-Content .gitignore

# git 初期化（未初期化の場合のみ）
if (-not (Test-Path ".git")) {
    git init
    git add -A
    git commit -m "first commit: 絵から生まれる音楽と物語"
}

# GitHub にリポジトリ作成 & プッシュ
$visibilityFlag = if ($isPrivate) { "--private" } else { "--public" }
$repoExists = gh repo view $repoName 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Warn "リポジトリ $repoName は既に存在します。スキップします"
} else {
    gh repo create $repoName $visibilityFlag --source=. --remote=origin --push
    Write-Ok "GitHubリポジトリを作成しました"
}

$githubUrl = "https://github.com/$ghUser/$repoName"
Write-Ok "リポジトリURL: $githubUrl"

# ─────────────────────────────────────────────
# 5. Netlify サイト作成
# ─────────────────────────────────────────────
Write-Step "Netlifyサイトを作成しています..."

netlify sites:create --name $siteName
if ($LASTEXITCODE -ne 0) {
    Write-Warn "サイト名 $siteName は使用済みの可能性があります"
    $siteName = Read-Host "  別のサイト名を入力してください"
    netlify sites:create --name $siteName
}

netlify link --name $siteName
Write-Ok "Netlifyサイトを作成しました"

# ─────────────────────────────────────────────
# 6. 環境変数（APIキー）を設定
# ─────────────────────────────────────────────
Write-Step "環境変数にAPIキーを設定しています..."

netlify env:set ANTHROPIC_API_KEY $apiKey
Write-Ok "ANTHROPIC_API_KEY を設定しました"

# ─────────────────────────────────────────────
# 7. 初回デプロイ
# ─────────────────────────────────────────────
Write-Step "初回デプロイを実行しています..."

netlify deploy --prod --dir public
Write-Ok "デプロイ完了！"

# ─────────────────────────────────────────────
# 8. 完了メッセージ
# ─────────────────────────────────────────────
$siteUrl = "https://$siteName.netlify.app"

Write-Host ""
Write-Host "  ┌──────────────────────────────────────────┐" -ForegroundColor Green
Write-Host "  │           セットアップ完了！🎉              │" -ForegroundColor Green
Write-Host "  └──────────────────────────────────────────┘" -ForegroundColor Green
Write-Host ""
Write-Host "  サイトURL   : $siteUrl"
Write-Host "  GitHub      : $githubUrl"
Write-Host "  Netlify管理 : https://app.netlify.com"
Write-Host ""
Write-Host "  以降の使い方：" -ForegroundColor Cyan
Write-Host "  1. ファイルを変更する"
Write-Host "  2. PowerShellで以下を実行："
Write-Host "     git add -A" -ForegroundColor White
Write-Host "     git commit -m '変更内容'" -ForegroundColor White
Write-Host "     git push" -ForegroundColor White
Write-Host "  3. Netlifyが自動でデプロイ → サイトに即反映！"
Write-Host ""
