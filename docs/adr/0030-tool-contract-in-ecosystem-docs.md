# ADR-0030: ツールの呼び出し規約をツール契約として docs/ecosystem に置く

- ステータス: 採用
- 日付: 2026-12-05
- 関連: `docs/ecosystem/tool-contract.md`, `docs/ecosystem/distro-plan.md`, `spec/v1/spec.md`（§1, §7）, ADR-0008, ADR-0009, ADR-0014, ADR-0015
- 改訂対象: ADR-0014（rollback の呼び出し規約を outturn の領分外とする決定は不変。定める時期と置き場所を「オーケストレータの設計時にオーケストレータ側の文書で」から「layat 1.0 の前に docs/ecosystem のツール契約で」へ改める）

## 背景

ADR-0014 は、rollback の呼び出し規約を outturn の領分外とし、オーケストレータの設計時に定めるとした。その後、呼び出し規約の置き場が無いまま、ツールと計画の間でずれが出た。layat は dry-run を `--dryrun` と綴り、distro-plan.md は `--dry-run` と書いている。layat は前提条件の検査（`check`）を持たず、`rollback` は 1 つ前の世代に戻すことしかできない。

layat は 1.0 で CLI のフラグとサブコマンドを安定させる。呼び出し規約をオーケストレータの設計まで待つと、layat 1.0 の後に互換を壊す変更が要る。

## 決定

- ツールの呼び出し規約を「ツール契約」として `docs/ecosystem/tool-contract.md` に置く。outturn の規格（spec / schema）には含めない。
- ツール契約の対象は、オーケストレータのパイプラインに入るツールに限る。
- 共通サブコマンドは `apply`・`rollback`・`check` とする。`check` は前提条件の検査を指し、その出力は spec §7 に従う。
- 共通フラグは `--json`・`--dry-run`・`--manifest <path>`・`--to <世代番号>`・`--root <dir>`・`--yes` とする。
- `rollback --to` を省略したときは 1 つ前の世代に戻す。オーケストレータは常に `--to` を渡す。
- stdin で宣言を受け取る共通の決まりは持たない。宣言は `--manifest <path>` で渡す。
- spec §7 の見出しを「前提条件の検査（check）」に改め、ツール契約の対象外のツールが持つ同名のサブコマンドは §7 に縛られないことを明記する。規範の中身は変えない。

## 根拠

- 結果は outturn、呼び出し方はツール契約と分けることで、ADR-0014 の「規格は結果エンベロープに限る」を保ったまま、オーケストレータが依存してよい呼び出し方を 1 か所に置ける。
- layat 1.0 の前に名前を決めれば、0.x のうちに改名でき、互換のための別名を持たなくて済む。
- `--dry-run` は GNU の慣行と distro-plan.md の記述に合う。
- `--to` があれば、パイプラインの途中で失敗したとき、どこまで戻すかをオーケストレータが明示できる。戻り先は `apply` のエンベロープの `generation.before`（→ ADR-0015）から分かる。
- stdin の口を全ツールに増やすのは、保守の手間に対して使う人が少ない。パイプで渡したいときは `tee` でファイルに書き出せば足りる。
- mitodoke の `check` は文書のつながりの整合を検査するもので、前提条件の検査とは性格が違う。パイプラインに入らないツールまで §7 の意味で縛る理由は無い。

## 影響

- `docs/ecosystem/tool-contract.md` を新設する。
- `docs/ecosystem/distro-plan.md`: standalone の原則 2 から `plan` を外し、ブート世代マネージャの I/F 例の `sync` を `apply` に改める。rollback プロトコルの節からツール契約へ誘導する。
- `docs/ecosystem/overview.md`: ドキュメントの表にツール契約を加える。
- `spec/v1/spec.md` §7: 見出しと対象の明記のみ。specVersion は上げない。
- ADR-0014: 改訂注記を追記する。
- 各ツールの現状との差分（layat の `--dryrun` の改名・`check` の追加・`rollback` の `--to` と `--dry-run` など）は、各ツールのリポジトリの issue で扱う。

## 棄却した代替案

- **オーケストレータの設計まで待つ**: layat 1.0 の後に互換を壊す変更が要る。
- **呼び出し規約を spec に入れる**: ADR-0014 が棄却したとおり、実行時の呼び出しをデータ構造の規格に混ぜると領分が崩れる。
- **dry-run を `plan` サブコマンドにする**: layat は dry-run を apply のモードとして扱い、`plan` サブコマンドを棄却している。apply の選択やフラグを plan 側に重ねて持つことになる。
- **`--manifest -` で stdin を全ツール共通にする**: 保守の手間に見合うほど使う人がいない。
- **mitodoke の `check` を別名に改める**: パイプラインの外のツールであり、利用者向けの名前を変える割に得るものが少ない。
