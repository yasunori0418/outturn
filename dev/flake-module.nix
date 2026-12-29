# 開発環境の出力(devShells / layat)。ルートの flake.nix が partitions.dev として読み込む。
{ inputs, ... }:
{
  imports = [
    # layat の flake-parts module。perSystem.layat.<name> を
    # flake.layat.<system>.<name> へ転置し、CLI から addressable にする。
    inputs.layat.flakeModules.default
    # mattpocock/skills 配置 config（perSystem.layat.skills）を切り出す。
    ./layat.nix
  ];
  perSystem =
    {
      config,
      inputs',
      pkgs,
      ...
    }:
    {
      devShells.default = pkgs.mkShell {
        packages = with pkgs; [
          # Nix
          nixd
          statix
          config.formatter
          # 規格の参照実装・検証
          go
          gopls
          cargo
          rustc
          rust-analyzer
          clippy
          rustfmt
          # フェッチ済みリポジトリ配置（pin 版）
          inputs'.layat.packages.layat
        ];
        shellHook = ''
          export REPO_ROOT=$(git rev-parse --show-toplevel)
          # mattpocock/skills を .claude/skills/ へ dogfood 配置する（project mode）。
          # 競合時は待たず skip（--no-wait）し no-op。
          layat apply skills -f "$REPO_ROOT" --no-wait
        '';
      };
    };
}
