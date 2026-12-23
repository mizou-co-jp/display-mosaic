# 引き継ぎ

## 現状

1.2.3（9）を 2026-12-23 に公開済み（GitHub Releases・Homebrew）。Developer ID で署名し、Apple の公証も済み。Apple シリコン専用（1.2.2 と同じ）。

- 先に全画面を不透明の板で覆い、取り込めた画面からモザイクに差し替える。失敗した画面は板のまま
- 解除の手段は 3 つ: 窓が受け取る Esc、モザイク中だけ登録する Esc のホットキー、マウスを動かすと出るボタン
- 取り込みは macOS 14 以降が ScreenCaptureKit、macOS 13 が従来の API
- 画面の抜き差し・解像度の変更・スリープからの復帰で覆い直す
- フィルタの端の黒ずみ、許可の判定、自動モザイクが再起動まで働かない不具合も修正済み
- `./scripts/check.sh` で、画面に何も出さずに主な動きを確かめられる

## 未確認（実際の画面では試していない）

- 別のアプリが前面・全画面表示のときの Esc とボタン、解除後に元のアプリへ入力が戻ること
- パスワード入力欄の使用中（システムがキー入力を保護している間）の Esc
- ScreenCaptureKit で取り込んだ絵の向き・大きさと、覆いや設定画面が写り込まないこと
- 複数の画面での抜き差し・解像度変更・スリープ復帰
- 画面収録の許可が無いときの案内と、板の上の文言
- macOS 13 での動作

## 次にやること

1. 上の未確認を実機で試す。直すものがあれば枝を切って PR にする
2. 次に出すときは `project.pbxproj` の `MARKETING_VERSION` と `CURRENT_PROJECT_VERSION` を上げ、`./scripts/release.sh <版>` を実行する
3. GitHub Releases に zip を載せ、`mizou-co-jp/homebrew-tap` の `Casks/display-mosaic.rb` の版と sha256 を更新する
