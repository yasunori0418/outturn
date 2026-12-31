{
  description = "outturn — result envelope specification: a single structured JSON document every ecosystem tool writes to stdout to report what actually happened";

  outputs =
    { self, ... }@args:
    let
      # 依存は flake の inputs ではなく .tack/pins.toml で管理する。
      # tack で outturn を固定する利用側の follows / omit_inputs は tackOverrides として届く。
      # 仮引数に書くと nix が flake の input とみなすため、args から取り出す。
      tack = (import ./.tack) { overrides = args.tackOverrides or { }; };
      # _ で始まる属性と __functor は tack の管理用なので、inputs として渡さない。
      pins = removeAttrs tack [
        "_meta"
        "_patched"
        "__functor"
      ];
      # flake-parts の inputs' は引数の inputs ではなく self.inputs を読むため、self 側にも載せる。
      inputs = pins // {
        self = self // {
          inputs = pins;
        };
      };
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    in
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      inherit systems;

      imports = [
        inputs.flake-parts.flakeModules.partitions
        # nix-unit の評価テストを checks に載せる flake-parts モジュール。
        inputs.nix-unit.modules.flake.default
      ];

      # 開発環境の出力を分け、packages・checks・lib の評価で layat と matt-skills を取得しないようにする。
      partitionedAttrs = {
        devShells = "dev";
        layat = "dev";
      };
      partitions.dev.module = ./dev/flake-module.nix;

      perSystem =
        { inputs', pkgs, ... }:
        let
          # outturn の Go 参照実装(CLI outturn-validate)。定義は
          # nix/pkgs/outturn-validate.nix に括り出し、packages.validate /
          # flake.lib.mkSchemaCheck と共有する。
          outturn-go = import ./nix/pkgs/outturn-validate.nix { inherit pkgs; };
          # Rust crate（rust/）と例のバイナリ。checks.rust と checks.rust-conformance で共有する。
          outturn-rust = import ./nix/pkgs/outturn-rust.nix { inherit pkgs; };
        in
        {
          packages.validate = outturn-go;

          # nix run .#validate -- envelope.json … 正の schema を store パスから既定注入。
          # 利用側は -schema で上書きできる(Go flag は後勝ち)。
          apps.validate = {
            type = "app";
            program = "${pkgs.writeShellScript "outturn-validate" ''
              exec ${outturn-go}/bin/validate -schema ${./schema/v1/envelope.schema.json} "$@"
            ''}";
          };

          checks = {
            # id 導出の Nix 実装がテストベクタと一致することを検証。
            id-vectors = pkgs.runCommand "outturn-id-vectors"
              {
                passAsFile = [ "result" ];
                result = builtins.toJSON
                  ((import ./nix/lib.nix { }).verifyVectors ./testdata/v1/id-vectors.json);
              } ''
              [ "$(cat $resultPath)" = "true" ] && touch $out
            '';

            # Go 参照実装のビルド + テスト(id-vectors 通過 + testdata 適合検証)。
            # outturn-go の build/checkPhase で go test ./... が走る。依存は
            # vendorHash で pin した FOD が取得するため vendor をコミットしない。
            go = outturn-go;

            # Rust crate（rust/）のビルドとテスト（id-vectors の通過と id の単体テスト）。
            # packages には出さない。
            rust = outturn-rust;

            # Rust の例（rust/examples/conformance.rs）の出力を outturn-validate で
            # 検証する（schema 検証と MUST のリント検査）。不適合なら失敗する。
            rust-conformance = pkgs.runCommand "outturn-rust-conformance" { } ''
              set -euo pipefail
              ${outturn-rust}/bin/conformance \
                | ${outturn-go}/bin/validate -schema ${./schema/v1/envelope.schema.json}
              touch $out
            '';

            # 適合ヘルパ mkSchemaCheck 自体の smoke test(dogfooding)。export した
            # lib.mkSchemaCheck に outturn の valid testdata を通し、検証器の配線・
            # schema 注入・find 集約が壊れていないことを outturn 自身の CI で固定する。
            schema-selftest = inputs.self.lib.mkSchemaCheck {
              inherit pkgs;
              testdataDir = ./testdata/v1/valid;
            };
          };

          # nix-unit: id 導出(nix/lib.nix)の値域・isAscii を評価テストで検証する。
          # sandbox 内で flake を再 import する。flake の inputs が無く依存を --override-input で
          # 渡せないため、tack が pin を取得できるようネットワークを許可する。
          nix-unit.allowNetwork = true;
          # nix-unit は clang の stdenv（darwin）で nativeBuildInputs を入れ子のリストにしており、
          # 入れ子を拒否する nixpkgs では評価に失敗するため、平坦にする。
          # https://github.com/nix-community/nix-unit/pull/339 を含む版へ更新したら外す。
          nix-unit.package = inputs'.nix-unit.packages.nix-unit.overrideAttrs (old: {
            nativeBuildInputs = pkgs.lib.flatten old.nativeBuildInputs;
          });
          nix-unit.tests = import ./nix/tests.nix {
            inherit (pkgs) lib;
            idLib = import ./nix/lib.nix { inherit (pkgs) lib; };
          };

          formatter = pkgs.nixfmt;
        };

      flake = {
        # outturn 規格の参照ライブラリ。id 導出(nix/lib.nix)に、適合ヘルパ
        # mkSchemaCheck を足して export する。
        lib = (import ./nix/lib.nix { inherit (inputs.nixpkgs) lib; }) // {
          # ツール側 testdata(自ツールの出力サンプル)を規格 schema で検証する
          # check derivation を生成する。Go 検証器(outturn-validate)をラップし、
          # 呼び出し規約・依存(vendorHash)は outturn 側に閉じる。呼び出し側は
          #   outturn.lib.mkSchemaCheck { inherit pkgs; testdataDir = ./testdata; }
          # だけで済む。testdataDir 配下の *.json を再帰的に全て検証する。
          mkSchemaCheck =
            { pkgs, testdataDir }:
            let
              outturn-go = import ./nix/pkgs/outturn-validate.nix { inherit pkgs; };
            in
            pkgs.runCommand "outturn-schema-check" { } ''
              set -euo pipefail
              # 対象 0 件はガード(-print -quit で 1 件見つけ次第打ち切る)。
              if [ -z "$(find ${testdataDir} -type f -name '*.json' -print -quit)" ]; then
                echo "outturn: ${testdataDir} 配下に検証対象の *.json が見つかりません" >&2
                exit 2
              fi
              # 検証本体は NUL 区切りで渡し、ファイル名の空白・グロブ・改行に頑健にする。
              # pipefail により validate の非 0 終了(schema 違反)は xargs 経由で伝播する。
              find ${testdataDir} -type f -name '*.json' -print0 | sort -z \
                | xargs -0 ${outturn-go}/bin/validate -schema ${./schema/v1/envelope.schema.json}
              touch $out
            '';
        };
      };
    };
}
