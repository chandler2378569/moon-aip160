# moon-aip160

[English](README.en.md) · [验收演示](DEMO.md) · [自动检查](https://github.com/chandler2378569/moon-aip160/actions)

以下示例基于仓库源码 0.2.0。已发布的 Mooncakes 0.1.0 仅支持原有接口，体验新增功能请从 GitHub 检出源码。

用纯 MoonBit 检查 API 查询条件，并在本地 JSON 数据上预演筛选结果。支持 [Google AIP-160](https://google.aip.dev/160) 的显式布尔表达式子集。无第三方运行依赖。

## 为什么要看分组

假设产品要求只返回开放的工单，且工单得分至少 80 或负责人在深圳。运行下面的演示，观察返回的括号和 ID。

```sh
moon run cmd/filter -- --demo
```

```json
{"grouping":"(state = \"open\" AND (score >= 80 OR owner.city = \"SZ\"))","ids":[1,2]}
```

AIP-160 的 OR 比 AND 结合得更紧。把前两个条件用括号包起来，已关闭的第 3 条深圳记录也会入选。对比 [P1 和 P2](examples/cases.json) 即可看到差异。P3 则演示第 4 条缺少 owner 时，不等比较也不会把它选出来。

## 为什么工单 4 没有入选

运行 `moon run cmd/filter -- --audit --demo`，会在原来的 `ids` 外得到 `rejected_ids: [3]` 和 `unknown_ids: [4]`。工单 3 已关闭，工单 4 的得分低于 80 且缺少城市，无法判断它是否满足第二个条件。补齐城市后可以重新筛选。

自定义输入使用 `--audit FILTER SCHEMA_JSON RECORDS_JSON`。三组 ID 各自保留输入顺序，按记录分类，不去重。遇到非法记录时整批报错，不返回部分结果。参见[库存补货样例](examples/inventory.json)。

## 本地运行

使用 [MoonBit 工具链](https://www.moonbitlang.com/download)，开发时版本为 moon 0.1.20261218、moonc 1.0.0-rc3。切换到仓库根目录执行。以下命令适用于 Bash 或 PowerShell 7.3+ 默认参数传递模式。

```sh
moon check
moon build
moon test
moon run cmd/filter -- 'score >= 80' '{"score":"int"}' '[{"id":1,"score":90},{"id":2,"score":60}]'
```

CLI 依次接收过滤表达式、字段表、对象数组三个参数。每行要求有非空字符串或数字 id，输出按输入顺序保留匹配项 ID。无参数时运行内置演示。命令行只适合小型非敏感样例。Windows PowerShell 5.1 可能剥离 JSON 引号，可使用 Python 3 运行 `python examples/verify.py`，核对 12 组筛选样例、7 组 CLI 错误诊断和 4 组兼容性与审计用例。Python 只负责验收驱动。

参数或数据无效时，CLI 退出码为 2，标准输出仍是 JSON。source 区分 arguments、schema、filter 和 records。表达式错误附带从 1 开始的 line、column（UTF-16 单元，CRLF 计一次换行）。单条记录的结构错误附带从 1 开始的 record 序号。错误对象不包含原始记录。

## 库接口

在同一模块的子包中导入根包，别名为 @aip，参见 [CLI](cmd/filter/main.mbt)。

```moonbit
let q = @aip.compile("tags:\"blue\"", { "tags": "string[]" })
println(q.explain())
println(q.matches({ "tags": ["blue", "red"] }))
```

compile 需要在允许抛错的上下文调用，或捕获 Invalid(code, offset, message)。表达式错误的 offset 从 0 开始，以 UTF-16 代码单元计。字段定义错误和外层 JSON 错误使用 0。编译会检查每个分支，即使某一行可以短路求值。编译后可重复调用 matches。

0.2.0 新增 `Filter::evaluate(row)`，返回 `Some(true)`、`Some(false)` 或 `None`。结果针对整条表达式。若某分支足以决定结果，其他字段缺失并不一定产生未知。原有 `matches(row)` 仅在结果为 `Some(true)` 时返回真。

## 支持范围

- 字段表为点路径到 int、string、string[] 的映射。每段为 ASCII 字母或下划线开头的标识符，余下可含数字。保留大写 AND、OR、NOT。标量路径不能同时作为另一字段的父节点。
- 支持括号、NOT、前缀负号、OR、AND。二元逻辑词两侧留空白。整数为有符号 32 位，字符串使用 JSON 双引号转义。两者都支持 =、!=、<、<=、>、>=。字符串遵循 MoonBit 默认比较，不做地区排序。数组用冒号精确匹配字符串成员。
- 本库将缺失、null 或类型不符的比较记为未知。NOT 未知仍是未知。OR 任一真则真，AND 任一假则假，其余无法确定的结果不入选。这是对组合条件的本地约定。字段表未声明的路径在编译阶段报错。
- NOT 后须有空白。连续否定要用括号明确分组，例如 `NOT (-score = 1)`。第 49 层左括号会触发深度错误。
- 字符串的 `=` 和 `!=` 可用单个星号匹配前缀或后缀，例如 `state = "open*"`、`owner.city != "*市"`。区分大小写。单独的星号匹配任意字符串（含空串），缺失字段仍为未知。多个星号或中间星号会报错。排序比较和数组成员检查中的星号按普通字符处理。
- 表达式最多 8192 个 UTF-16 单元、512 个词法单元、48 层括号。首版不含模糊搜索、隐式连接、函数、时间类型、完整 Map 语义和 SQL 生成。空表达式返回错误。
- 词法分析在 lexer.mbt。parser.mbt 的 conjunction 调用 alternatives，因此 OR 先分组。eval.mbt 负责确定性分组展示和求值。未使用动态执行或数据库。

## 参考与披露

语义参考 [AIP-160](https://google.aip.dev/160)，测试数据为虚构示例。OpenAI Codex 参与设计、实现、测试与文档编写。适用 MIT 许可。
