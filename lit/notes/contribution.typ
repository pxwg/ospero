#import "/reader/book.typ": card-source
#show: card-source

= 贡献指南 <contribution>

从@meet-ospero[]开始了解项目架构与设计思想。我们希望 @home 作为一个@lp[]项目，其代码库本身能你@motivation-instead-of-abstraction[]，实现@independence:understanding-in-every-level，进而构建面向@meet-ospero:long[长期知识组织]的代码优化。

== 从 Issue 开始 <contribution:issues>

最快参与项目的方式是提交 GitHub Issue！请先使用 Issue 说明你遇到的问题。

想提交修改时，请先在 Issue 中说明要解决的问题，已有相关 Issue 可以直接沿用。

== 项目概览 <contribution:1>

=== 卡片规范 <contribution:2:1>

一张卡片讲清一个概念、一项设计决定或一个实现问题。重点在于，@lp[]并不是对代码的二次重解释——这没有任何意义。文学编程应该@motivation-instead-of-abstraction[]，后者由静态的代码展示，而前者则是文学变成应当记述的部分。在写作过程中，对@motivation-instead-of-abstraction[动机]的追踪应该是行文的重点，而代码应该由 @lp-tangle 过程输出。

下面的例子可以保存为 `lit/notes/observation-report.typ`。

```typst
#import "/reader/book.typ": card-source
#show: card-source

= 观察报告 <observation-report>

诊断如何与卡片对应，可以从@local-to-global[]的组装阶段读起。
```

标题末尾的 `<...>` 是卡片 ID。新建顶层笔记时，请使用简短、唯一的 ID，并用它作文件名。修改标题时保留已有 ID，让其他卡片的引用继续有效。`@id[]` 在阅读器中显示目标标题，需要在句子里使用其他措辞时写成 `@id[别名]`。

可以手动创建文件，也可以从仓库根目录运行 `./lit/edit`，进入项目的 Neovim 配置后用 `:LitNew` 创建卡片。单独预览卡片时，在仓库根目录运行 `typst compile --root lit lit/notes/contribution.typ /tmp/ospero-contribution.pdf`，并按需替换输入路径。单独编译时，跨文件引用默认显示目标 ID，完整的标题与跳转可在 HTML 阅读器中检查。

=== 修改实现 <contribution:code>

如果改动涉及由文学源码导出的文件，请同时更新 `lit/notes/` 中对应的代码块和仓库中的源码副本。可以先在卡片里修改代码，再运行 Tangle，把生成结果与仓库中的文件对照。卡片里的说明也要随行为变化更新，尤其是接口的约束、失败时的行为和选择当前做法的原因。

在仓库根目录运行以下命令。文学工具需要 `opam` 环境中的 OCaml, Dune 和 `yojson`，Weave 还需要 Typst。

- `./lit/build tangle` 把代码写入 `lit/out/`。涉及导出源码时，检查相关产物与仓库中对应的文件是否一致。
- `./lit/build weave` 刷新 `lit/index.html`。打开阅读器，检查改动涉及的标题、链接和代码块。
- `opam exec -- dune runtest` 运行测试。涉及文学构建或自举工具时，可以用 `python3 lit/check.py` 检查两代 Tangle 产物、HTML 阅读器和生成的项目。

== 提交与拉取请求 <contribution:2>

提交消息写明改动的对象和结果。拉取请求中请链接相关 Issue，简述改动解决了什么问题，并列出实际运行的检查。新增或调整卡片时，附上卡片 ID，方便审阅者在阅读器中定位。

== AI 使用 <contribution:3>

你可以用 AI 辅助甚至代劳重复工作，但应当注意，如果你让 AI 代表你发布 Issue、拉取请求或提交等内容，请先亲自审核内容，确认你愿意以自己的名义发布：你对这些内容和操作承担与亲自提交时同等的责任。
