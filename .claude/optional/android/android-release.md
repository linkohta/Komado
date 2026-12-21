# Android アプリのリリース

Google Play で配信する Android アプリのリリースの決まり。`versioning.md` と `/release` に足す Android 固有のことだけを書く。

このファイルはテンプレートのオプション（`.claude/optional/android/`）から `/setup-project` か `/adopt-template` でコピーしたもの。
テンプレートの更新で上書きされるので書き換えず、変えたいことは CLAUDE.md の「プロジェクト固有のルール」に書く。

## バージョン

- `versionName` は SemVer の 3 つの数字そのまま（`1.2.3`）にし、接尾辞（`-beta` など）は付けない。タグ `v<versionName>` と 1 対 1 に対応させるため。
- `versionCode` はリリースのたびに前回から 1 増やす。`versionName` から計算しない（`1.2.3` → `10203` のような式は、桁あふれや hotfix の順番で破綻しやすいため）。
- 一度 Play にアップロードした `versionCode` は、公開しなかったビルドのものでも二度と使えない。内部テストで問題が見つかったら、同じ `versionName` のまま `versionCode` だけ上げて出し直さず、修正の PR をマージして PATCH を上げた新しいリリースを作る。タグ・GitHub Releases・Play のビルドを 1 対 1 に保つため。
- 記載箇所はアプリのモジュールの `build.gradle.kts` の `defaultConfig`（または version catalog）。どこにあるかを CLAUDE.md の「コマンド」に書く。リリースの PR では `versionName` と `versionCode` だけを変える。

## パッケージ名と公開される名前

- `applicationId`・`namespace`・ソースの Kotlin / Java のパッケージは、`com.masterlink193.<アプリ名>` の形にする（例: `com.masterlink193.komado`）。`<アプリ名>` は英小文字と数字だけにする。
- 本名・GitHub のユーザー名・メールアドレス・自分のものでないドメインなど、個人情報に結び付きうる文字列は使わない。`applicationId` は Play ストアの URL やインストールした端末から誰でも見られ、公開後は変えられないため。
- `applicationId` は Play に一度公開すると変えられない（変えると別のアプリになる）。公開済みでこの形でないアプリは、`applicationId` だけを例外として残す。
  - CLAUDE.md の「プロジェクト固有のルール」に、残している `applicationId` と理由を書く。
  - リポジトリの Variables に `ANDROID_APPLICATION_ID_EXCEPTION` としてその `applicationId` を設定する。設定しないと、リリースのワークフローが止まる。
  - `namespace` とソースのパッケージは公開後も変えられるので、この形に直す。
- 同じ理由で、アップロード鍵の証明書の所有者名にも個人情報を入れない。GitHub Releases に添付する APK の署名から誰でも読めるため。鍵は `keytool -genkeypair -v -keystore upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=masterlink193"` のように作る。すでに個人情報の入った鍵を使っているなら、作り直して Play Console からアップロード鍵のリセットを申請する。

## 署名

- Play App Signing を使う。アプリの署名鍵は Google が保管し、リポジトリと CI で扱うのはアップロード鍵だけにする。
- キーストアとパスワードはコミットしない。`.gitignore` の「プロジェクト固有」欄に `*.jks`・`*.keystore`・`keystore.properties`・`local.properties` を入れる。
- アップロード鍵の原本とパスワードは、リポジトリの外（パスワードマネージャーなど）に保管する。失くしたら Play Console からアップロード鍵のリセットを申請する。
- CI では次の GitHub Secrets から署名する。手元でリリースビルドするときは、同じ名前の環境変数を設定する。

  | Secret | 中身 |
  | --- | --- |
  | `ANDROID_UPLOAD_KEYSTORE_BASE64` | キーストアを base64 にしたもの（`base64 -w0 upload.jks`、macOS は `base64 -i upload.jks`、PowerShell は `[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload.jks"))`） |
  | `ANDROID_UPLOAD_KEYSTORE_PASSWORD` | キーストアのパスワード |
  | `ANDROID_UPLOAD_KEY_ALIAS` | 鍵の別名 |
  | `ANDROID_UPLOAD_KEY_PASSWORD` | 鍵のパスワード |

- アプリのモジュールの `build.gradle.kts` では、環境変数があるときだけ release に署名の設定を付ける。無いときに設定の段階で失敗させると、debug ビルドまで通らなくなるため。署名されていないまま配布しないことは、リリースのワークフローが署名を検証して止める。

  ```kotlin
  android {
      signingConfigs {
          create("release") {
              // CI（android-release.yml）がキーストアを復元してパスを渡す。手元では同じ名前の環境変数を設定する。
              System.getenv("ANDROID_UPLOAD_KEYSTORE_PATH")?.let { storeFile = file(it) }
              storePassword = System.getenv("ANDROID_UPLOAD_KEYSTORE_PASSWORD")
              keyAlias = System.getenv("ANDROID_UPLOAD_KEY_ALIAS")
              keyPassword = System.getenv("ANDROID_UPLOAD_KEY_PASSWORD")
          }
      }
      buildTypes {
          release {
              if (System.getenv("ANDROID_UPLOAD_KEYSTORE_PATH") != null) {
                  signingConfig = signingConfigs.getByName("release")
              }
          }
      }
  }
  ```

## GitHub Releases に付けるもの

- `.github/workflows/android-release.yml` が、GitHub Releases でリリースを公開したときに署名済みの AAB と APK をビルドし、そのリリースに添付する。Play へのアップロードは手で行う（下記）。
  - アプリのモジュールが `app` でない、JDK 17 以外が要る場合は、リポジトリの Variables（Settings → Secrets and variables → Actions → Variables）に `ANDROID_APP_MODULE`・`ANDROID_JAVA_VERSION` を設定する。ワークフローは書き換えない。
  - ビルドした APK の `versionName` がタグと違えば失敗する。バージョンを上げ忘れたリリースを出さないため。
  - `applicationId` が `com.masterlink193.` で始まらず、`ANDROID_APPLICATION_ID_EXCEPTION` とも一致しなければ失敗する（上記「パッケージ名と公開される名前」）。
- 添付する APK はアップロード鍵で署名される。Play から入れたアプリ（Google のアプリ署名鍵で署名）とは署名が違うので、互いに上書きで更新できない。リリースノートの末尾に次の一文を入れる。アプリ署名鍵とアップロード鍵を同じにしている場合は不要。
  > APK は Google Play 版とは署名が異なるため、Google Play から入れたアプリに上書きでインストールすることはできません。
- R8 の `mapping.txt` はリリースに添付せず、ワークフローの成果物（Artifacts）にだけ残す。難読化を解く情報を公開しないため。Play には AAB に含まれて届く。

## Play への配信

Play Console の操作はユーザーが行う。Claude は `/release` の最後に、次の手順とリリースノート（「このバージョンの新機能」。言語ごとに 500 文字以内）をユーザーに渡す。

1. GitHub Releases から AAB をダウンロードし、**内部テスト** トラックに新しいリリースとしてアップロードする。
2. 内部テスターとして Play ストアから更新を入れ、下の「内部テストで確かめること」を確認する。
3. 問題が無ければ、同じリリースを **製品版** に昇格し、**段階的公開** で出す。目安は 20% → 50% → 100% で、各段階で 1 日以上置き、Android vitals のクラッシュと ANR が前の版より増えていないことを見て上げる（割合と日数は CLAUDE.md で変えてよい）。
4. 問題が出たら段階的公開を停止する。Play では前の版に戻せない（`versionCode` を下げられない）ので、修正して PATCH のリリースを出す。

クローズドテストは任意。外部の人に先に試してもらいたい機能があるときに、内部テストと製品版の間に挟む。

## チェックリスト

`/release` で作るリリースの PR の説明に、次の項目をそのまま入れて確認する。

### リリースの PR で確かめること

- [ ] `versionName` がリリースのバージョン、`versionCode` が前回から 1 増えている
- [ ] 前回のリリース以降に足したパッケージ・リソース・ストアの掲載情報に、個人情報に結び付きうる文字列が入っていない
- [ ] `targetSdk` が [Play の対象 API レベルの要件](https://developer.android.com/google/play/requirements/target-sdk)（毎年更新される）を満たしている
- [ ] 前回のリリース以降に権限・SDK・収集するデータを足した場合は、Play Console のデータ セーフティと権限の申告を更新した
- [ ] R8（`isMinifyEnabled`）を有効にしている場合は、release ビルドを実機で起動して主な画面を通した（R8 で消えたクラスによるクラッシュは debug ビルドでは出ないため）

### 内部テストで確かめること

- [ ] 前のバージョンを入れた端末から Play で更新し、データ・設定が引き継がれている（新規インストールだけで確かめない）
- [ ] 主な機能が動く
- [ ] ストアに出すリリースノートの内容が今回の変更と合っている
