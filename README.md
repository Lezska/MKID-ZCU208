# MKID-ZCU208

MazinLab 第三代 MKID 读出系统 [MKIDGen3](https://github.com/MazinLab/MKIDGen3) 在 AMD ZCU208 开发板上的移植版本。FPGA 设计和板端软件针对 RFSoC4x2 开发，本仓库包含为 ZCU208 所做的修改。

开发进度、上板验证步骤和各部分脚本的使用方法见 [docs/development.md](docs/development.md)。

## 当前状态

| 项目 | 状态 |
|---|---|
| Block Design 脚本 | 已通过 Vivado 2024.1 的加载和验证 |
| 工程脚本 | 已完整运行通过，综合、实现和 bitstream 生成约需 4 小时 |
| bitstream | 已生成，时序全部满足；512 MHz 时钟域的裕量为 0，没有余量 |
| 板端软件 | 已通过语法检查和替身测试，尚未在板上运行 |
| CLK104 时钟寄存器文件 | 已生成并核对，尚未在板上验证 |
| 上板验证 | 尚未进行 |
| PPS 输入 | `pps_trig` 和 `pps_comp` 尚未分配引脚 |

## 目录结构

| 路径 | 内容 |
|---|---|
| `mkidgen3/` | 板端和主机端 Python 软件包 |
| `mkidgen3/config/` | CLK104 时钟寄存器文件，文件名以 `ZCU208_` 开头的两份用于本开发板 |
| `firmware/zcu208/gen3_top_zcu208.tcl` | ZCU208 版 Block Design 脚本 |
| `firmware/create_top_level_prj_zcu208.tcl` | ZCU208 版工程脚本 |
| `firmware/zcu208/` | 约束文件、辅助脚本、预生成的 bitstream 和硬件描述文件 |
| `firmware/blocks/` | 各个 IP 核，其中部分由 Vitis HLS 生成 |
| `scripts/`、`tests/` | 客户端脚本和测试脚本 |
| `notebooks/` | 上游的实验材料 |
| `docs/development.md` | 开发进度和脚本使用说明 |
| `docs/on-board-guide.md` | 上板操作指南 |
| `docs/porting-changes.md` | 从 RFSoC4x2 移植到 ZCU208 的改动清单 |
| `archive/rfsoc4x2/` | 只适用于 RFSoC4x2 的固件和文档，见其中的说明 |

## 开发环境

| 用途 | 要求 |
|---|---|
| 构建 bitstream | Vivado 2024.1 |
| 重新生成 HLS IP | Vitis HLS 2024.1 |
| 开发板镜像 | PYNQ 3.1.1 的 ZCU208 镜像 |
| Python | 3.10 或更高版本 |

## 时钟方案

CLK104 子卡上的 LMK04828B 内部振荡器频率为 3072 MHz。

| 信号 | 频率 | 说明 |
|---|---|---|
| `PL_CLK` | 122.88 MHz | 从 B8 引脚输入 FPGA |
| `PL_SYSREF` | 10.24 MHz | 从 B10 引脚输入 FPGA |
| ADC 参考时钟、DAC 参考时钟 | 512 MHz | 送入 ADC 和 DAC 各自的 2 号通道组 |
| LMX2594 参考时钟 | 102.4 MHz | 由 LMK04828B 提供 |
| LMX2594 输出 | 512 MHz | 送入 ADC 的 1 号通道组和 DAC 的 0 号通道组，本设计未使用 |

当前的两份时钟寄存器文件选用 CLK104 板上的晶振作为参考。需要改用外部 10 MHz 参考时，要重新生成 LMK04828B 的寄存器文件。

## 构建 bitstream

1. 执行 Vivado 的环境设置脚本，然后在仓库根目录运行：

   ```bash
   cd firmware
   vivado -mode batch -source create_top_level_prj_zcu208.tcl
   ```

   这一步只创建工程，目录为 `firmware/gen3_top_zcu208_prj/`。

2. 运行实现并生成 bitstream：

   ```bash
   open_project gen3_top_zcu208_prj/gen3_top_zcu208_prj.xpr
   launch_runs impl_1 -to_step write_bitstream -jobs 8
   wait_on_run impl_1
   ```

3. 生成的文件：

   | 文件 | 位置 |
   |---|---|
   | bitstream | `gen3_top_zcu208_prj/gen3_top_zcu208_prj.runs/impl_1/gen3_top_wrapper.bit` |
   | 硬件描述文件 | `gen3_top_zcu208_prj/gen3_top_zcu208_prj.gen/sources_1/bd/gen3_top/hw_handoff/gen3_top.hwh` |

   PYNQ 要求这两个文件的主体文件名相同，使用前需要重命名。

预生成的文件在 `firmware/zcu208/` 下，文件名为 `gen3_top_zcu208.bit` 和 `gen3_top_zcu208.hwh`，可以直接使用。

## 板端部署

以下步骤尚未在板上验证。

1. 把 PYNQ 3.1.1 的 ZCU208 镜像写入 SD 卡，并启动开发板。
2. 把本仓库复制到开发板上，安装软件：

   ```bash
   sudo pip install -e '.[server,plotting]'
   ```

3. 运行时需要设置的环境变量：`BOARD=ZCU208`，`XILINX_XRT=/usr`。
4. 时钟配置使用的配置项名称为 `4.096GSPS_MTS_dualloop`。

## 上板验证

按以下顺序验证：

1. 运行时钟配置，确认 CLK104 上的锁定指示灯点亮。
2. 加载 bitstream，确认 DDR4 校准完成。
3. 确认 ADC 的 2 号通道组和 DAC 的 2 号通道组收到 512 MHz 时钟。
4. 执行多通道同步，再做环回测试。
5. 接入中频链路，验证谐振器读出。

## 注意事项

- **时序没有余量**：512 MHz 时钟域的裕量是 0，修改设计后需要重新检查时序。
- **布线必须使用单线程**：多线程布线时 Vivado 会崩溃，工程脚本已设置为单线程。
- **工程目录不能太长**：Windows 限制路径长度为 260 个字符，路径过长会导致综合失败。
- **PL DDR4 为 32 位**：ZCU208 的 PL DDR4 是两个独立的 32 位控制器，本设计只使用其中一个，容量为 4 GB。

## 与上游的主要差异

| 部分 | 修改内容 |
|---|---|
| FPGA 器件和板卡设置 | 改为 ZCU208，`xczu48dr-fsvg1517-2-e` |
| 处理器系统 | 采用 ZCU208 的预设配置 |
| 外部时钟 | `PL_CLK` 改为 122.88 MHz |
| PL DDR4 | 改用板卡接口，数据宽度从 512 位降到 256 位 |
| LED 和时钟引脚 | 按 ZCU208 的引脚重新分配 |
| 板端软件 | 多通道同步和时钟配置支持 `ZCU208`，`xrfdc` 和 `xrfclk` 不再固定版本 |

## 许可证

沿用上游的 GNU 通用公共许可证第三版，见 [LICENSE](LICENSE)。
