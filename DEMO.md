# 三分钟复现指南

在项目根目录运行以下命令。只看第一段演示需要 MoonBit，完整验收还需要 Python 3。Windows 可将 python3 换成 python。

## 1. 查看条件分组

~~~sh
moon run cmd/filter -- --demo
moon run cmd/filter -- --audit --demo
~~~

默认输出保留 grouping 和 ids。第二条命令应输出以下内容，键顺序不影响结果。

~~~json
{"grouping":"(state = \"open\" AND (score >= 80 OR owner.city = \"SZ\"))","ids":[1,2],"rejected_ids":[3],"unknown_ids":[4]}
~~~

先看 grouping，再看工单 3。它的城市是深圳，但已经关闭。若把表达式改为 (state = "open" AND score >= 80) OR owner.city = "SZ"，它也会入选。两种条件见 [P1 和 P2](examples/cases.json)。

## 2. 用库存记录检查数据质量

[库存样例](examples/inventory.json) 筛选在售且库存小于 5 的商品。运行下节的验证脚本会自动加载该文件。

| 商品 | 结果 | 原因 |
|---|---|---|
| P01、P06 | 命中 | 在售，库存分别为 2、0 |
| P02 | 排除 | 库存等于 5，未低于阈值 |
| P04 | 排除 | 已下架，库存缺失不影响结论 |
| P03、P05 | 未知 | 在售，但库存分别缺失、误填为字符串 |

可以在临时副本中把 P05 的字符串 "3" 改为数字 3。先预测结果，再将 expected 中的 P05 移到 P06 前面，重跑验证。

## 3. 复现质量检查

~~~sh
moon fmt --check
moon check --deny-warn
moon build
moon test --target wasm
moon test --target wasm-gc
moon test --target js
python3 examples/verify.py
moon package --list
~~~

每个目标应通过同一套 26 项测试。Python 驱动依次核对 12 组筛选样例、7 组错误诊断和 4 组输出契约，包括错误时不返回半批数据。最后一条只检查打包清单，不上传。

## 4. 对照实现

- [词法分析](lexer.mbt) 与 [解析和字段检查](parser.mbt) 在读取记录前检查全部表达式分支。
- [求值](eval.mbt) 用 Bool? 保存三种结果。[真值表测试](evaluation_test.mbt) 覆盖 AND 与 OR 各九种组合。
- [CLI](cmd/filter/main.mbt) 负责 JSON 解码、记录编号、错误定位及分类输出。库本身不要求记录带 id。
- 实现边界、参考来源与 AI 辅助声明见 [README](README.md)。
