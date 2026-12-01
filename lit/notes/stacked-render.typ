#import "/reader/book.typ": card-source, chunk
#show: card-source

= Stack UI <stacked-render>

受到 #link("https://notes.andymatuschak.org/About_these_notes")[Andy's Working Note] 的启发，我们默认的网页展示使用的是被我们称为 _Stacked UI_ 的布局模式。这个布局模式的关键在于观察到，阅读 @zettelkasten-intro[]的卡片，本质上是一种将@stacked-render:linear[]的过程。

== 知识图结构的线性化 <stacked-render:linear>

通常对 @zettelkasten-intro[Zettelkasten 知识网络]的阅读是从一个特定感兴趣的节点开始的。在阅读卡片对应的文本之后，读者将不可避免地需要查询其中某些概念的具体阐释——这本质就是点击文本中内联链接的过程。因此，这将是一个比较过程，即，给定的父节点将成为一个上下文，而原子化内联链接对应的卡片将成为“更高分辨率”的精细阐述，读者将通过比较精细阐述本身与其在上下文中的具体含义，更进一步理解父节点所需传达的信息本身。这在图论中本质上对应着从一个父节点出发，用一条既已存在的边连接到某个子节点的过程。

注意到，这个子节点可以成为新的父节点，因此可以继续上述操作生成一个知识节点子集 $tilde(V) subset V$，其中按添加顺序引入一个序关系 $v_(i) in tilde(V)$，并将焦点设置为其中的某个元素 $v_(n)$ 上，其中引入规则：当出边的终点 $v$ 满足 $v in tilde(V)$ 时，不建立新边，而是只将焦点重设到这个元素上；反之则建立边，将新的子集设置为 $tilde(V) -> tilde(V)-{v_(>n)} + {v_(n+1)=v}$ 并将焦点设置在 $v_(n+1)$ 上。归纳法可以证明，这事实上给出了一个@linear[线性]子图。
