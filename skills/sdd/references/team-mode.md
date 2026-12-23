# 约定: 团队模式

`conventions.md` 的一部分. 只有 `docs/sdd/sdd.json` 存在且 `mode` 是 `team` 时才读; 没有这个文件一切照个人模式.

## 团队模式: 多人共用一个 sdd 仓库

个人模式下所有编号都是 "本机看得到的最大号 + 1", 多人各自提交必然撞号; 两个 CR 改同一条目时, 后落实的
会把先落实的覆盖掉. `docs/sdd/sdd.json` 存在且 `mode` 是 `team` 时进入团队模式, 没有这个文件一切照旧:

```json
{"mode": "team", "authors": ["alice", "bob"], "release_owner": "alice", "since": "2026-12-05"}
```

- **名字**: 每人 `git config --global sdd.author <名字>` 配一次 (2-12 个小写字母, 必须在 `authors` 名册里).
  不从 `user.name` 推. 名字表示 **立的人**, 接手别人的 CR 不改号. `sdd.py whoami` 看当前配置.
- **编号**: CR / REQ / 错题本 L 号按 "名字 + 本人序列" 分配 (`new-cr` `new-req` `lessons --next-id`), 序列看本机
  加所有远端分支, 本机多个会话之间加锁. REQ 里新增条目用 `sdd.py next-item <REQ> FR|BR|AC|OQ [--count N]` 取号
  (`AC-bob-3`), 它把在途 CR 变更表里已写的新增号也算进去 -- 不再手数最大号. 老号 (`AC-240`) 不改名, 新旧并存.
  `since` 之后新建的文件还是老格式, `validate` 报错.
- **条目原文指纹**: 变更表写好后 `sdd.py pin CR-x` 把挂的每条已有条目的原文指纹写进 CR 头部 `baseline`
  (脚本写, 不手改), 并列出挂了同样条目的在途 CR (本机 + 远端分支, 即别人推上来的 PR) -- 有就先和对方对齐.
  `status` / `validate` 重算比对, 条目在立 CR 之后被别人改过就报出来并指出是谁; 落实前 `sdd.py check CR-x --strict`
  必须通过: 不通过就照 REQ 的新原文改本 CR 的现行 / 变更后, 再 `pin`; 改动若改变了本 CR 的结论, 回到用户.
- **INDEX.md 不入库** (`init` 补进 `.gitignore`): 纯生成物, 入库只会让每个 PR 都冲突.
- **上线文档两份**: 上线负责人 (`release_owner`) 的 `release/` 照旧只在他本机 (含 runbook / ops / 执行记录).
  其他成员跑 `new-spec` / `new-seed` 时, 上线文件建在入库的 `release-inbox/` (不分批次, 不要求先定批次),
  随 CR 的 PR 提交; 只写变量名, 密钥值线下交给负责人. 负责人用 `sdd.py release-inbox [批次]` 看并入状态
  (未并入 / 已并入 / 并入后又改了), `sdd.py release-import CR-x` 并入本机 `release/<批次>/` (批次由负责人定,
  写进 CR 的 `release:`). 对方之后再改, `release-import` 只给差异, 不覆盖本机那份 (里面已有生产取值与执行记录);
  合完跑 `release-import CR-x --merged`. `new-runbook` 在这一批收件箱没并完时拒绝写手册. 一批在生产上线做完后
  `release-inbox --clean <批次>` 删掉已并入的收件箱文件.
