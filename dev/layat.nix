# mattpocock/skills を outturn repo root の .claude/skills/ へ配置する layat の
# project mode config を flake-parts module として切り出す。
# layat の flakeModules.default（dev/flake-module.nix の imports が読む）を前提に、
# perSystem.layat.skills へ manifest を宣言する。
#
# `layat apply skills -f <リポジトリのルート>` でビルドし、各 skill を .claude/skills/<name>
# へ store-symlink 配置する。root = projectRoot（git toplevel）なので配置先は
# repo root 配下。配置物は .gitignore 済み（.claude/skills/*）の ephemeral。
{ inputs, ... }:
let
  layatLib = inputs.layat.lib;

  # 展開する skill を明示列挙する（mattpocock/skills の skills/ 配下の相対パス）。
  # layat のドッグフーディング構成と同じ集合を配置する。
  skillSubpaths = [
    "engineering/grill-with-docs"
    "engineering/improve-codebase-architecture"
    "engineering/prototype"
    "engineering/setup-matt-pocock-skills"
    "engineering/tdd"
    "engineering/to-spec"
    "engineering/to-tickets"
    "engineering/triage"
    "productivity/grilling"
    "productivity/handoff"
  ];

  # skill ごとに { ".claude/skills/<name>" = entry; } を組む。
  # target = .claude/skills/<skill 名>、配置元は skills/<category>/<name> の subpath。
  skillEntries = builtins.listToAttrs (
    map (p: {
      name = ".claude/skills/${baseNameOf p}";
      value = {
        # tack の type = "fetch" の pin は store path の文字列になる。layat の src は文字列を
        # 受け付けないため、flake input と同じ形に包む。
        src.outPath = inputs.matt-skills;
        subpath = "skills/${p}";
      };
    }) skillSubpaths
  );
in
{
  perSystem =
    { pkgs, ... }:
    {
      # perSystem.layat.skills → flake.layat.<system>.skills へ自動転置される（layat flakeModule）。
      layat.skills = layatLib.mkManifest {
        inherit pkgs;
        root = layatLib.projectRoot;
        entries = skillEntries;
      };
    };
}
