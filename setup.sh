#!/bin/bash
set -e

# =============================================
#  自動セットアップスクリプト
#  GitHub リポジトリ作成 → Netlify 連携 → 公開
# =============================================

CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
RESET='\033[0m'
BOLD='\033[1m'

step() { echo -e "\n${CYAN}▶ $1${RESET}"; }
ok()   { echo -e "${GREEN}✔ $1${RESET}"; }
warn() { echo -e "${YELLOW}⚠ $1${RESET}"; }
fail() { echo -e "${RED}✖ $1${RESET}"; exit 1; }

echo -e "${BOLD}"
echo "  ┌──────────────────────────────────────────┐"
echo "  │   絵から生まれる音楽と物語 — 自動セットアップ  │"
echo "  └──────────────────────────────────────────┘"
echo -e "${RESET}"

# ─────────────────────────────────────────────
# 0. 必要ツールの確認
# ─────────────────────────────────────────────
step "必要なツールを確認しています..."

check_tool() {
  if ! command -v "$1" &>/dev/null; then
    fail "$1 がインストールされていません。\n  → インストール方法: $2"
  fi
  ok "$1"
}

check_tool git   "https://git-scm.com/"
check_tool gh    "brew install gh  または  https://cli.github.com/"
check_tool netlify "npm install -g netlify-cli"

# ─────────────────────────────────────────────
# 1. 設定の入力
# ─────────────────────────────────────────────
step "設定を入力してください"

# リポジトリ名
DEFAULT_REPO="image-music-novel"
read -p "  GitHubリポジトリ名 (Enter = ${DEFAULT_REPO}): " REPO_NAME
REPO_NAME="${REPO_NAME:-$DEFAULT_REPO}"

# Netlify サイト名
DEFAULT_SITE="${REPO_NAME}"
read -p "  Netlifyサイト名    (Enter = ${DEFAULT_SITE}): " SITE_NAME
SITE_NAME="${SITE_NAME:-$DEFAULT_SITE}"

# プライベートリポジトリにするか
read -p "  リポジトリをPrivateにしますか？ [y/N]: " IS_PRIVATE
IS_PRIVATE="${IS_PRIVATE:-N}"

# Anthropic API キー
echo ""
read -s -p "  Anthropic APIキー (sk-ant-...): " ANTHROPIC_KEY
echo ""

if [ -z "$ANTHROPIC_KEY" ]; then
  fail "APIキーが入力されていません"
fi

echo ""
echo -e "  ${BOLD}設定確認:${RESET}"
echo    "  ├── GitHubリポジトリ : ${REPO_NAME}"
echo    "  ├── Netlifyサイト名  : ${SITE_NAME}"
echo    "  ├── 公開設定         : $([ "${IS_PRIVATE,,}" = 'y' ] && echo Private || echo Public)"
echo    "  └── APIキー          : ${ANTHROPIC_KEY:0:12}..."
echo ""
read -p "  この設定で続行しますか？ [Y/n]: " CONFIRM
CONFIRM="${CONFIRM:-Y}"
[ "${CONFIRM,,}" = "n" ] && { warn "セットアップをキャンセルしました"; exit 0; }

# ─────────────────────────────────────────────
# 2. GitHub 認証確認
# ─────────────────────────────────────────────
step "GitHub の認証状態を確認しています..."

if ! gh auth status &>/dev/null; then
  warn "GitHubにログインしていません。ブラウザが開きます..."
  gh auth login
fi
ok "GitHub 認証済み ($(gh api user --jq .login))"

# ─────────────────────────────────────────────
# 3. Netlify 認証確認
# ─────────────────────────────────────────────
step "Netlify の認証状態を確認しています..."

if ! netlify status &>/dev/null; then
  warn "Netlifyにログインしていません。ブラウザが開きます..."
  netlify login
fi
ok "Netlify 認証済み"

# ─────────────────────────────────────────────
# 4. Git 初期化 & GitHub リポジトリ作成
# ─────────────────────────────────────────────
step "GitHubリポジトリを作成しています..."

cd "$(dirname "$0")"

# .gitignore
cat > .gitignore << 'EOF'
node_modules/
.netlify/
.env
.env.local
*.log
.DS_Store
EOF

# git 初期化（未初期化の場合のみ）
if [ ! -d ".git" ]; then
  git init
  git add -A
  git commit -m "first commit: 絵から生まれる音楽と物語"
fi

# GitHub にリポジトリ作成 & プッシュ
VISIBILITY_FLAG=$([ "${IS_PRIVATE,,}" = "y" ] && echo "--private" || echo "--public")

if gh repo view "$REPO_NAME" &>/dev/null; then
  warn "リポジトリ ${REPO_NAME} は既に存在します。スキップします"
else
  gh repo create "$REPO_NAME" $VISIBILITY_FLAG --source=. --remote=origin --push
  ok "GitHubリポジトリを作成しました"
fi

GITHUB_USER=$(gh api user --jq .login)
GITHUB_URL="https://github.com/${GITHUB_USER}/${REPO_NAME}"
ok "リポジトリURL: ${GITHUB_URL}"

# ─────────────────────────────────────────────
# 5. Netlify サイト作成 & GitHub 連携
# ─────────────────────────────────────────────
step "Netlifyサイトを作成してGitHubと連携しています..."

# サイト作成
netlify sites:create --name "$SITE_NAME" || {
  warn "サイト名 ${SITE_NAME} は使用済みの可能性があります"
  read -p "  別のサイト名を入力してください: " SITE_NAME
  netlify sites:create --name "$SITE_NAME"
}

# サイトをこのディレクトリにリンク
netlify link --name "$SITE_NAME"

# GitHub と自動デプロイ連携
netlify build:create \
  --repo "${GITHUB_USER}/${REPO_NAME}" \
  --branch main \
  --build-cmd "" \
  --publish-dir "public" 2>/dev/null || true

ok "Netlify サイトを作成しました"

# ─────────────────────────────────────────────
# 6. 環境変数（APIキー）を設定
# ─────────────────────────────────────────────
step "環境変数にAPIキーを設定しています..."

netlify env:set ANTHROPIC_API_KEY "$ANTHROPIC_KEY"
ok "ANTHROPIC_API_KEY を設定しました"

# ─────────────────────────────────────────────
# 7. 初回デプロイ
# ─────────────────────────────────────────────
step "初回デプロイを実行しています..."

netlify deploy --prod --dir public
ok "デプロイ完了！"

# ─────────────────────────────────────────────
# 8. 完了メッセージ
# ─────────────────────────────────────────────
SITE_URL=$(netlify status --json 2>/dev/null | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('site_url',''))" 2>/dev/null || echo "https://${SITE_NAME}.netlify.app")

echo ""
echo -e "${GREEN}${BOLD}"
echo "  ┌──────────────────────────────────────────┐"
echo "  │           セットアップ完了！ 🎉              │"
echo "  └──────────────────────────────────────────┘"
echo -e "${RESET}"
echo    "  サイトURL     : ${SITE_URL}"
echo    "  GitHub        : ${GITHUB_URL}"
echo    "  Netlify管理   : https://app.netlify.com"
echo ""
echo -e "${CYAN}  以降の使い方：${RESET}"
echo    "  1. ファイルを変更する"
echo    "  2. git add -A && git commit -m '変更内容' && git push"
echo    "  3. Netlifyが自動でデプロイ → サイトに即反映！"
echo ""
