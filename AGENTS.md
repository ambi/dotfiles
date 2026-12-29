# エージェント指示

作業を記録するときは `new-issue`、記録した作業に取り組むときは `work-on-issue` を使う。
開発の規則は[開発ガイド](docs/development/README.md)にある。

このファイルは、このリポジトリで作業するときの指示である。
全リポジトリに共通の指示は `machine-setup/dot-agents/AGENTS.md` にあり、mise が `~/.agents/AGENTS.md` に配置する。

## 開発プロセスの設定

ここにない設定項目は[デフォルト](docs/development/settings.md)を使う。

| 設定項目 | 値 |
| --- | --- |
| 開発記録の言語 | issue と Pull Request は日本語、コミットは英語 |
| リモート issue の管理先 | GitHub Issues（https://github.com/ambi/dotfiles/issues） |
| 局所検査 | シェルスクリプトは `shellcheck <ファイル>`、Zsh の設定は `zsh -n <ファイル>`、mise による配置とタスクは `tests/apply-copies.sh` |
| 集約検査 | `mise run check` |
| 設計文書 | 設計方針と理由は `DESIGN.md`、セットアップと日常の操作は `README.md` |
