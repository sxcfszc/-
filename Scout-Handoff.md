# 配当株スカウター Ver.67　開発引き継ぎ

2026年12月26日確認 ｜ Sites の最新ソース 2ee8ff3（2026年12月22日）｜ 日本語・日本時間

**最初に読むファイル** は source/worker/index.ts、scout.ts、scout.html の順。以下のパスは原則 source/ からの相対パス。ZIPの FILES.tsv は全171ファイルのパス・サイズ・SHA-256一覧。元の README.md は主に基盤の案内なので、この資料を優先する。

## 1　何をするアプリか

日本株の登録銘柄を、今期配当・過去の増配・将来の還元方針・財務余力で比較する。会社が示した予想や下限、配当利回りからの逆算、前期実績、登録値、独自試算は根拠が異なる。数値だけでなく、対象期、基準日、出典、分割基準も引き継ぐ。全上場会社を常に網羅する仕組みではない。

| 画面・ダイアログ | 操作 |
|---|---|
| 銘柄比較 | 配当・成長、割安度・財務、将来配当・10年試算、増配履歴、会社予想・普通配当、還元・事業方針、成長・配当余力の7表示 |
| 絞り込み・集計 | 検索、業種、利回り、財務指標、保存条件、並べ替え、目標利回りとの差 |
| 銘柄詳細・配当履歴 | 配当グラフ、配当性向、増減配、根拠資料、個人メモ |
| 将来配当予測 | 会社計画と試算、対象年度、条件、利回りの比較 |
| 画面設定 | 表示列、列順、列幅、行高、文字サイズ、テーマ、財務健全性の並べ替え |
| 銘柄登録・編集 | コード照合、名称・業種、登録配当、KabuScopeからの追加候補確認 |
| 株価・財務の更新／取得充足率 | 更新実行、取得状況、保留理由 |
| データ管理・復元 | Excel入出力、バックアップ、復元、削除済み銘柄の管理 |
| 調査依頼 | 資料URL、画像、日本語OCR、依頼状況・結果 |
| アプリの追加・更新 | インストール案内、オフライン保存、再読込 |

これらは主に同じ / にある表とダイアログ。画面ごとのURLはない。編集・個人データの操作には所有者権限が必要。

## 2　構成と起動

| ファイル | 役割 |
|---|---|
| worker/index.ts | Cloudflare Workerの入口。/ と専用APIを先に処理し、それ以外をvinextへ渡す |
| worker/scout.ts | HTMLを ?raw で返す。認可、D1保存、入力検証、バックアップと復元 |
| worker/scout.html | 4,093行。HTML、インラインCSS、素のJavaScript、初期データ、画面処理。メインUIの変更先 |
| worker/sync.ts、providers.ts | 更新処理、キュー、ロック、外部API接続 |
| worker/analysis.ts、policy.ts、history.ts | 会社予想更新、累進判定、履歴 |
| worker/calc.ts、per.ts、math46.ts | 株価・決算反映、新PER、試算 |
| worker/registration.ts、industry.ts、roster.ts、kabuscope.ts | 登録候補、業種、登録一覧索引、外部候補取込 |
| worker/protect.ts、research.ts | 保存履歴、メモ、復元、調査依頼 |
| public/ | PWA、アイコン、ExcelJS、JSZip、Tesseract.js、日本語学習データ、ライセンス |
| db/、drizzle/ | Drizzle定義、SQL 3本と管理情報。実行時作成の表もある |
| app/、components/、lib/、hooks/、examples/、vendor/ | React関連基盤、共通部品、接続補助、例。app/page.tsxだけでは本体を移せない |
| scripts/、vite.config.ts、package*.json、.openai/hosting.json | ビルド、テスト、依存固定、バインディング。元のプロジェクトIDは置換済み |
| NIGHTLY.md、RESEARCH.md | 定期作業と調査依頼の運用資料。実行中のスケジューラや認証情報は含まない |

Node.js 22.13.0以上。検証環境は24.24.0。固定依存は Vite 8.0.13、vinext 1.0.0-beta.5、TypeScript 5.9.3、React 19.2.6、Next.js 16.3.4、Wrangler 4.92.0。フロント本体はDOM操作。サーバーとDBが必要なので、HTMLを直接開くだけでは保存・同期できない。

### 新しいローカル環境での確認

ZIPを隠しディレクトリごと展開し、空のローカルD1だけで以下を実行する。既存DBに初期SQLを再実行しない。Bash用。

```bash
cd source
npm ci --ignore-scripts
npm run build
for file in drizzle/*.sql; do
  node node_modules/wrangler/bin/wrangler.js d1 execute DB --local \
    --config dist/server/wrangler.json --persist-to .wrangler/state \
    --file "$file" || exit 1
done
npm start
```

表示されたローカルURLで /api/stocks が {"version":0} を返せば空DBの読取りに成功。画面には埋め込みの265銘柄が初期候補として出る。これを本番復元と取り違えない。開発時は npm run dev も用意されている。DBの参照先と認証状態は起動方法ごとに確認する。

## 3　保存先とデータ構造

### サーバー側

Cloudflare D1（SQLite互換）の DB バインディング。R2は未設定。主データは共有1セットで、個々の利用者用ポートフォリオに分割していない。

| テーブル | 主な列と用途 |
|---|---|
| portfolio | id=1、version 整数、records JSON文字列、updated ISO日時、meta JSON文字列 |
| ir_roster | page、codes、updated。銘柄コード索引 |
| scout_settings | uid、config、stamp。利用者別の画面設定。新しいstampを優先 |
| scout_notes / scout_usage | codeと本文・時刻、利用回数・最終利用。所有者用 |
| scout_vault / scout_trash | 日7・週4・月3・P枠3のスナップショット、削除行・付帯情報・メモ。ごみ箱は30日経過分を清掃 |
| scout_backup_key / scout_sync_lock | 復元署名用の秘密値、更新ロックと期限。ソースに値はない |
| registration54 | コード別の登録プレビューと期限 |
| research46 / files46 / history46 | 調査依頼、状態・結果・OCR、分割画像、履歴。通常の全件バックアップとは別 |

最初の2表を drizzle/*.sql で作成し、他は関連処理で作成。DDL.sql は確認用にソースから抽出した一覧。DBダンプではない。

records は **1行57要素固定、0始まり**。最大4,000行、保存本文は4,800,000バイトまで。コードは文字列に正規化して照合し、重複を禁止。要素は数値・文字列・null。項目名が不明な旧列も削除・詰め替えをせず保持する。画面専用の派生列を57要素の後ろに足して保存しない。

| 添字 | 意味 |
|---|---|
| 0–5 | 累進の原印、増配関連、連続増配、業種、コード、社名 |
| 6–9 | 利回り、新PER、PER、PBR。表示の利回りは選択基準で変わる |
| 10–18 | 増配率、EPS・純利益成長、配当性向、FCF利回り、カバー、ROE、配当政策、安全域 |
| 19–23 | 10年後利回りの複写、ネットキャッシュ、増配倍率、将来増配率・倍率 |
| 24–26 | 旧列を保持。26は再計算時に登録配当÷株価 |
| 27–32 | 株価、10年前配当、登録配当、EPS、BPS、ストック性 |
| 33–36 | 旧列を保持 |
| 37–44 | 時価総額、純利益、流動資産、負債、投資有価証券、同70%、ネットキャッシュ、新PER |
| 45–47 | 旧列を保持 |
| 48–56 | 基準・5年・10年配当、各利回り、基準・5年・10年EPS |

株価・1株額は円、集計財務額は百万円。利回りやROEの内部小数と、会社の目標DOE・配当性向等のパーセント値を混同しない。非金融の新PERは（時価総額－ネットキャッシュ）÷純利益。ネットキャッシュは流動資産＋投資有価証券×0.7－負債。金融は画面側で株価÷直近3期（不足時2期）の平均EPSを別計算する。

APIでの形を示す架空例。records は説明のため空にしており、投入用ではない。

```json
{
  "version": 7,
  "records": [],
  "updated": "2026-12-01T00:00:00Z",
  "meta": {
    "info": {
      "1234": {
        "asOf": "2026-11-30",
        "year": "2026/03",
        "guidance": {
          "term": "2027/03", "amount": 100, "previous": 90,
          "forecastEPS": 210, "published": "2026-11-10",
          "note": "中間決算で年間額を確認", "url": "https://example.org/ir.pdf"
        },
        "revisions": [["2026-12-01","2027/03",100,"https://example.org/ir.pdf"]]
      }
    }
  }
}
```

meta.info[コード] に guidance、estimate、hist、policy、dividendIR、revisions、dividendChanges、planRecord、基準日や保留理由などを格納。全体には更新状態 night 等がある。会社予想なし、明示的な未定（amount=null）、無配（0）を区別する。r[29] は登録配当なので会社予想を直接書き込まない。保存前にversionを読み、成功後に再取得して件数・対象行・meta・履歴を照合する。競合時は最新値に対して差分を再確認する。

### 端末側

- localStorage は scout.columns.22（列や絞り込み）、scout.display.v45（表示）、scout.filters.45（条件セット）、scout.autoFill（補完）、scout.public.offline（端末保存）。DividendScout.order.v04 は旧設定の読み取り。
- Cache Storage にシェルと任意の閲覧用コピーを別保存。アプリ本体による IndexedDB 直接利用は確認されない。ドメイン変更で端末設定やキャッシュは自動移行されない。

## 4　API・サービスと移行時の境界

| エンドポイント | 機能 |
|---|---|
| GET /api/stocks、POST /api/stocks | 一覧取得、所有者の保存・復元・候補取込 |
| GET・POST /api/settings | 認証ユーザーの設定 |
| GET /api/backup | 所有者の署名付きJSON |
| POST /api/private、/api/research | メモや復元、調査依頼と画像・結果 |
| POST /api/check、/api/sync | 接続確認、株価・財務更新、予想・方針・履歴保存、定期処理 |

- IRBANK v1 は利用枠、銘柄、株価、財務等。EDINET v2 は提出書類一覧。Yahoo!ファイナンスの企業プロフィールHTMLから業種を補う。企業IR・TDnetは出典と外部調査に使用。10時と18時の独立調査は外部の実行担当が必要で、Workerだけでは完結しない。
- KabuScopeはURLフラグメント #kabu1= で最大20候補を受信し、所有者が確認して登録。OCRは同梱の日本語Tesseract.jsで端末処理。調査依頼を送信すると画像・OCRがDBに入る。ExcelはExcelJSとJSZipを使用。
- 移行先で設定する名前は DB、SCOUT_OWNER、SCOUT_WRITER_HASH、IRBANK_API_KEY、EDINET_API_KEY。実値は別管理。鍵をHTMLやGitへ入れない。Sitesの認証・定期実行用資格情報は移行先で再構成する。
- 現状はSitesの信頼済みユーザーID・メールヘッダーに依存。独立公開前に認証を置き換え、外部からの同名ヘッダーを境界で除去する。アプリ層の GET /api/stocks は所有者以外にも records と meta を返す。元サイトと同じ閲覧制限を移行先でも設け、公開可能項目を確認する。所有者のnotesは別扱い。
- バックアップ形式 scout2 は records・meta・notes に対するHMAC署名を元DBの鍵で検証する。空DBの新しい鍵では元署名は通らない。元環境で検証した上で認証済みの移行処理で取り込み、移行先で再署名するか、管理者が保護された経路でDB全体を移す。署名検証を無効にしない。設定、依頼画像、履歴、復元枠は別途照合する。

## 5　PWAの挙動

実ファイルは public/scout.webmanifest と public/scout-sw.js。HTMLからルート直下を参照する。

- id・start_url・scope は /、name は配当株スカウター、short_name は配当株、lang は ja、display は standalone。背景 #f3f6f8、テーマ #102f42。PNG 192・512・maskable 512。180px版とSVGも同梱。
- トップウィンドウで /scout-sw.js を scope /、updateViaCache none で登録。scout-shell-1 にホーム、マニフェスト、SVG、PNG4種を保存。認証情報を送らずリダイレクトを拒否。ホームは200のHTMLと専用マーカーを確認。skipWaiting、旧シェル削除、clients.claimを実行。
- 同一オリジン、クエリなし、指定GETのみネットワーク優先。ホームはナビゲーション時だけ。通信失敗時にキャッシュを利用。HTTPエラー全般を代替する設計ではない。APIや認証、POST、外部サイトはSWの対象外。
- 画面側で scout-public-v1 の /__offline/stocks に version・updated・records・meta を保存。単独起動時は既定オン、通常ブラウザは既定オフ。オフにすると削除。通信断では閲覧のみ、メモと編集を止める。OCRやExcel用の追加JSはシェル対象外。初回オフライン起動やオフライン書込みには対応しない。

## 6　ソース全文と検証

ZIPの source/ に主要コード全文、ロックファイル、画像、OCR資産、テスト、運用文書を配置。ソースの変更は .openai/hosting.json のプロジェクトID置換と、scout.html に埋め込まれた外部資料1件の署名付きURLのクエリ除去のみ。該当リンクは再取得が必要な場合がある。元のコード内にある初期銘柄、参考配当履歴、公開IRリンクを含む。本番DB、署名鍵、ログイン情報、個人メモ、依頼画像、Git履歴、node_modules、ビルド出力は含まない。

検証では依存導入とビルド成功。空のローカルD1にSQL 3本を適用し、/api/stocks の version=0、マニフェスト・SW・192pxアイコンのHTTP 200を確認。実機インストール、外部API、所有者ログイン、本番データの復元は未検証。既存サイトへの書込み・再公開は行っていない。

## 7　確認できた問題と次の開発

**再現した失敗**　既存の scripts/check-*.cjs は14本中13本成功。check-kabuscope.cjs がPWA初期化まで抜き出すため、Node環境で window is not defined になる。ブラウザ上の取込障害を示す結果ではない。抽出をKabuScope部分だけに限定した別添パッチで全14本の成功を確認した。元ソースには未適用。必要なら source/ で次を実行する。

```bash
git apply --check ../kabuscope-test.patch
git apply ../kabuscope-test.patch
for testfile in scripts/check-*.cjs; do node "$testfile" || exit 1; done
```

| 優先度 | 残る課題・改善候補 | 完了の目安 |
|---|---|---|
| 移行前 | 認証と閲覧範囲、データ移行、ジョブの移設 | 非所有者の書込み拒否、件数・金額・出典・メモ・画像の一致、旧新ジョブの二重更新なし |
| 高 | scout.html の初期データを別JSONへ分離。Workerが seed・plans・anchors を文字列分割しており、整形だけでも壊れ得る | HTML整形後も起動し、登録・予想・履歴テストに通る |
| 高 | ルート直下前提のURLと認証リダイレクトを検証 | HTTPS実機で初回導入、更新、通信断、復帰、端末保存オフを確認 |
| 中 | 未取得の配当予想・将来計画の補完と出典の追跡 | 分割、記念配当、未定、無配を区別し、最終計画年度と資料ページを表示 |
| 中 | 過去の要望に基づく検討案。金融株の含み損益・自己資本関連指標、目標利回りまでの株価差率 | 銀行・保険で定義を分け、現行の利回り差（pt）と必要な株価変化率（%）を区別 |

最後の2項目は改善候補。確定した不具合や実装期限を意味しない。
