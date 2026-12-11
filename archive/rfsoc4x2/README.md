# RFSoC4x2 归档

本目录存放只适用于 Real Digital RFSoC4x2 开发板的文件，它们从仓库原来的位置移到这里，内容没有改动。ZCU208 的构建不会用到这些文件，保留它们仅用于对照上游设计。

| 路径 | 内容 | 原位置 |
|---|---|---|
| `firmware/bd/` | 11 个 Block Design 脚本，其中 `gen3_top.tcl` 是上游的主设计 | `firmware/bd/` |
| `firmware/create_top_level_prj.tcl` | 上游的工程脚本 | `firmware/` |
| `firmware/rfsoc4x2_board_files/` | RFSoC4x2 的板卡定义文件 | `firmware/rfsoc4x2_board_files/` |
| `firmware/constraints/` | RFSoC4x2 的引脚约束：`mts.xdc`、`pl_ddr4.xdc`、`rgb_leds.xdc` | `firmware/constraints/` |
| `firmware/old_constraints/` | 上游基础设计的旧约束 | `firmware/old_constraints/` |
| `docs/mts_4x2.md` | 在 RFSoC4x2 上启用多通道同步补丁的步骤 | `docs/` |
| `docs/pynq_deviations.md` | 针对 RFSoC4x2 镜像的修改记录 | `docs/` |

ZCU208 版的 Block Design 脚本 `firmware/zcu208/gen3_top_zcu208.tcl` 是以 `firmware/bd/gen3_top.tcl` 为基础修改的，两者可以对照查看。
