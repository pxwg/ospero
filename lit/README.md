# Ospero 的 Typst 文学编程环境

LSP + Neovim + Ospero based 文学编程环境，工具代码为 AI Slop(Done)，文学部分为人类撰写 (WIP)。

## 构建网页

需要 opam、OCaml 5.5.1 或更新版本，以及支持 HTML 导出的 [Typst](https://typst.app/open-source/#download) CLI。在配置好 OCaml 的 opam switch 中安装构建依赖，然后从仓库根目录运行：

```sh
opam install 'dune>=3.24.2' yojson
./lit/build weave
```
