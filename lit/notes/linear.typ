#import "/reader/book.typ": card-source, chunk
#show: card-source

= 线性化 <linear>

虽然说@zettelkasten-intro[知识图谱]是由图结构构成，但人在阅读过程中最标准的理解方式是线性化的——这与大多数人无法并行处理信息的局限性有关。设计一般阅读机制的过程，就是找到某种线性化知识图谱的过程。

其中，@stacked-render:linear，对应着在知识图谱中遍览某一个知识主题的过程，由 @stacked-render 实现；某个特定知识节点的展呈过程也是局部的线性叙事，其中应当允许将不同节点按线性序组织起来 (其中不同节点作为不同子节)，这事实上对应着 @transclusion 机制 (在 @home 中通过 @action[]实现)。
