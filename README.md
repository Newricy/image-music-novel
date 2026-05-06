# 絵から生まれる音楽と物語

画像をアップロードすると、AIが音楽（Web Audio API で実際に演奏）と小説を自動生成するWebアプリです。

## フォルダ構成

```
image-music-novel/
├── public/
│   └── index.html          ← フロントエンド
├── netlify/
│   └── functions/
│       └── generate.js     ← APIキーを隠すサーバーレス関数
├── netlify.toml            ← Netlify設定
└── README.md
```

## Netlifyへのデプロイ手順

### 1. APIキーを取得
https://console.anthropic.com/ でAnthropicのAPIキーを取得する。

### 2. Netlifyにデプロイ
1. https://app.netlify.com/ にアクセスしてアカウント作成（無料）
2. 「Add new site」→「Deploy manually」を選択
3. **`image-music-novel` フォルダごと**ドラッグ＆ドロップ
4. デプロイ完了（数秒）

### 3. 環境変数にAPIキーを設定
1. Netlifyのサイト管理画面を開く
2. 「Site configuration」→「Environment variables」を開く
3. 「Add a variable」をクリック
4. Key: `ANTHROPIC_API_KEY`、Value: 取得したAPIキー（`sk-ant-...`）を入力
5. 「Save」→ 「Deploys」タブから「Trigger deploy」→「Deploy site」で再デプロイ

### 4. 完成
発行されたURL（例: `https://your-site.netlify.app`）にアクセスして使える！

## 仕組み

```
ブラウザ
  ↓ /api/generate （APIキーなし）
Netlify Function（サーバー側）
  ↓ Anthropic APIキーを付けて転送
Anthropic API
```

APIキーはNetlifyの環境変数に保存されるため、ユーザーには見えません。
