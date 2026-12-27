# Tetorica FM2612 Synth — Tauri

[hello_ymfm_wasm の Synth](https://github.com/kyorohiro/hello_ymfm_wasm/tree/main/docs/synth) をデスクトップアプリとして使う Tauri 2 シェルです。
FM音色編集、鍵盤演奏、VGM / VGZ / S98 からの音色取り込み、TFI / VGI、イベント録音と looper は取り込んだ Synth の機能です。

## 起動

Node.js 22以上、Python 3、Rust と [Tauri のビルド環境](https://v2.tauri.app/start/prerequisites/) が必要です。

```sh
npm ci
npm run dev
```

`dist/` に Synth 本体を含めています。起動時のダウンロードや別の本体リポジトリは不要です。
WebView の標準ファイル選択・ドロップを使い、音色を取り込みます。音声準備後に鍵盤を押して演奏してください。
TFI / VGI と録音 JSON の書き出しはネイティブの保存ダイアログを開きます。
`Reset Offline Cache` は確認ダイアログの後、アプリの画面を再読み込みします。

画面左上のハンバーガーメニューに **Import**、**Export**、**Audio output** をまとめています。
隣の Pin ボタンで最前面表示を切り替えます。選択中はボタンが点灯し、もう一度押すと解除します。
最前面表示はアプリを起動している間の設定です。ブラウザ版には Pin ボタンを表示しません。

## 音色セットと Files

**Files** ボタンでファイル一覧を表示・非表示にできます。音色ファイルを選ぶと、既存の Synth で編集・演奏できます。
**Save** は編集中の音色を Cassette 内のファイルに保存します。組み込み音色や Custom は **Save…** で新しいファイル名を付けます。
一覧から **Duplicate／Rename／Delete／New folder** を使えます。同じ操作は右クリックでも開け、削除や名前変更は **Undo** で戻せます。
未保存の音色を切り替えるときは Save／Discard／Cancel を選びます。

VGM の取り込みは `/presets/<元ファイル名>/` に追加します。同じ元ファイル名でも別のフォルダーを作り、前のセットを上書きしません。
TFI／VGI のフォルダー構成と Cassette ZIP は FM Playground と共通です。メニューの **Import → Cassette…** と
**Export → Cassette · ZIP** で行き来できます。Synth が編集しない code・sample・`.git`・空フォルダー・metadata も保持します。
取り込んだコードは Synth では実行しません。

保存したファイルと Files の表示状態は、このアプリの IndexedDB に draft として保存し、次回起動時に復元します。
ブラウザ版や FM Playground の保存領域とは独立しています。アプリ間の共有やバックアップには Export Cassette を使ってください。
未保存の編集、演奏・録音・Looper の状態は draft に含めません。Cassette は ZIP／展開後ともに 16 MiB までです。

新しい音色は VGI を既定としています。TFI はオペレーター、algorithm、feedback、VGI はそれらに加えて pan／AMS／PMS を保存します。
Chip LFO、DAC、operator AM、CH3 special mode は各形式に含められないため、セッションの操作として扱います。

## 音声出力

画面左上のハンバーガーメニューから **Audio output** を開き、**Web Audio** または **Native (Rust)**
を選べます。Native はシステムの既定デバイスで開始します。別の機器を使う場合は
デバイスを選び、**Apply device** を押してください。

音源・FX・表示・録音・ルーパーは引き続き Web Audio / AudioWorklet で動き、
その最終出力をバイナリ Tauri IPC で Rust に渡します。Rust の CPAL が音声機器へ
出力します。Node sidecar、Audify、ローカル通信サーバーは使いません。
切り替え時は演奏・録音・ループ再生を停止し、録音データと確定したループは残します。
デバイスエラーが起きると演奏を止めて Web Audio に戻り、理由を表示します。

機器のサンプルレートに合わせてリサンプリングし、独立した時計のずれは緩やかに
補正します。キューは4パケットに制限し、古い音声が溜まり続けないようにしています。
WebView の音源処理とメインスレッドの IPC 転送は必要なので、Native を選んでも
UI の長い停止による欠音を完全に防ぐものではありません。

## Synth 本体を更新する

手動で用意した **Synth の release ZIP** のパスを指定します。置き場所・名前は自由です。
`--version X.Y.Z`を付けると、取り込みと同時にTauriアプリの版番号も変更できます。

```sh
npm run import:release -- ./xxx.zip --version X.Y.Z
npm test
npm run dev
```

`X.Y.Z`は今回のアプリ版（数字3区切り）へ置き換えます。ZIPのファイル名やWeb版番号とは独立です。
省略した従来の`npm run import:release -- ./xxx.zip`は、アプリ版を変更しません。
指定時は`package.json`、`package-lock.json`、`src-tauri/Cargo.toml`、
`src-tauri/Cargo.lock`の自分のcrate、`src-tauri/tauri.conf.json`を揃えます。
依存パッケージは更新せず、`release.lock.json`はWeb取り込み元の記録のままです。
`--check`や`--record-local-changes`と`--version`は併用できません。
リリース時は取り込み後に`sh deploy_mac.sh`等でビルドを確認してから、
`dist/`、`release.lock.json`と上記5ファイルを最終commitへ含め、tagを作成します。
取り込みコマンド自体はビルド・commit・tag・pushを実行しません。

`index.html` と `synth.js` が ZIP のルートにある配布物を使います。
`dist/` と `release.lock.json` を更新し、ZIP と各ファイルの SHA-256 を記録します。
動作確認後、取り込みで変更したファイルを同じコミットに含めてください。ZIP は Git に含めません。
`dev` / `build` 前の検査では、取り込み原本と明示的に記録したローカル変更を照合します。

## ソースを編集・再利用する

`dist/synth.js`がアプリの入口です。`dist/synth_keyboard.js`などの各モジュールやCSSを直接編集できます。
元のJavaScriptモジュールを実行する構成なので、編集後のbundle／minifyは不要です。
`dist/generated/*_wasm.js`はWASM用の生成loaderなので、コンパイラーが出力した短縮コードです。
音源の元ソースとライセンスは同梱のsources／ライセンス案内を参照してください。

```sh
# dist/synth.js や関連モジュール、CSSを編集する
npm run record:edits
npm run dev
# 追加編集後は、dev/buildの前にもう一度記録する
npm run record:edits
npm run build
```

`record:edits`は変更・追加ファイルのSHA-256と任意ファイルの削除を、
取り込みZIPのSHA-256に紐づく **local-changes.json** へ記録します。
`index.html`と`synth.js`は残してください。
`release.lock.json`と元ソースのreceiptは変更しません。原本の記録と改造の記録を分けています。

起動・ビルド時は原本と記録済み変更を合成して照合します。後から加えた未記録の変更、
別ZIP用のmanifest、不正な相対パス、symlinkは拒否します。すべて原本へ戻して記録するとmanifestを削除します。
改造版を共有するときは、編集した`dist/`と`local-changes.json`を一緒に保存してください。
新しいZIPの取り込みに成功すると`dist/`を置き換えてmanifestを消すので、先に改造をcommitまたはコピーしてください。
不正なZIPでは現在のファイルとmanifestを保持します。`desktop/`の接続コードも通常どおり編集できます。

## ビルド

```sh
npm run build
```

macOS の `.app` は `src-tauri/target/release/bundle/macos/` に出ます。
アプリ名は Tetorica FM2612 Synth、識別子は `net.tetorica.fm2612-synth`。他の Tetorica アプリとは別です。

## 確認

```sh
npm test
python3 scripts/import_release.py --check
cargo test --locked --manifest-path src-tauri/Cargo.toml
```

実機の低音量出力テスト（約400 ms）は、音声機器を使える環境で明示的に実行します。

```sh
cargo test --locked --manifest-path src-tauri/Cargo.toml native_device_smoke -- --ignored --nocapture
```

macOS の既定スピーカーで Rust 出力を確認済みです。Windows / Linux の音声機器と、
別々の機器での長時間の時計補正は未確認です。Linux のビルドには `libasound2-dev`
が必要です（CI に追加済み）。

ZIP の検査・破損時の既存 dist 保持、ネイティブ保存へのバイト列受け渡し、画面再読み込みを検証します。
macOS の実アプリで画面表示・Rust 出力への切り替えを確認済みです。バイナリ転送、
クレジット制御、リサンプリング、出力変更時の録音・ループ保持、エラー復帰にも
回帰テストがあります。既存の TFI 保存・再取り込み・再読み込みも引き続き検証対象です。
Windows / Linux の実アプリ操作、複数デバイスでの長時間演奏は別途確認してください。

## 配布

GitHub Actions の **Build Desktop** は macOS ARM64 / x86_64、Windows x86_64、Linux x86_64 / ARM64 をビルドします。
手動実行では Artifacts、`v*` タグの push では Draft Release に DMG / NSIS / DEB / AppImage を添付します。
タグを作る前に package.json / package-lock.json、Cargo.toml / Cargo.lock、tauri.conf.json のアプリ版番号を揃えてください。
署名・公証・自動更新は未対応です。CI と各 OS の動作はローカル macOS ビルドとは別に確認が必要です。

## 構成

- `dist/`：上流 ZIP の内容と、明示的に記録したローカルの改造。
- `desktop/desktop-interface.js`：保存・再読み込み・最前面表示の接続。ローカルの main 画面だけに適用。
- `desktop/audio-interface.js` / `audio-worklet.js`：出力設定と最終 PCM の捕捉。
- `src-tauri/src/audio.rs`：Rust 出力デバイス・バイナリ IPC・バッファ管理。
- `src-tauri/`：ウィンドウ・標準メニュー・保存ダイアログ・ビルド設定。
- `scripts/import_release.py`：ZIP の取り込みと整合性確認。

同梱の音源・第三者ライセンスは `dist/LICENSE` と `dist/THIRD_PARTY_LICENSES.txt` を参照してください。

Tauri シェル独自コードは BSD-3-Clause（`LICENSE`）です。

## macOS DMG notarization

Run `./deploy_mac.sh` with `APPLE_PASSWORD` set in the environment to build and notarize the signed disk images.
Use `./deploy_mac.sh --notarize-only` to process existing signed images for the configured version without rebuilding.
DMG submission can also use a Keychain profile set via `NOTARY_PROFILE`. Valid stapled tickets skip submission.
Stapling updates each DMG in place. Distribute only after the signature, ticket and Gatekeeper checks pass.
