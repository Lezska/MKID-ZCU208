# 从 RFSoC4x2 移植到 ZCU208 的改动清单

本清单列出把 MKIDGen3 从 Real Digital RFSoC4x2 移植到 AMD ZCU208 时所做的全部改动。每项改动都给出了 RFSoC4x2 上的原值和 ZCU208 上的新值。两块板使用同一款 ZU48DR 芯片，因此 MKID 的信号处理链路和 RFDC 的配置都没有改动。

RFSoC4x2 版的文件保存在 `archive/rfsoc4x2/`，可以与 ZCU208 版对照查看。

## 改动一览

| 类别 | 改动 | 涉及的文件 |
|---|---|---|
| 器件与板卡 | 器件型号、板卡定义、Vivado 版本 | Block Design 脚本、工程脚本 |
| IP 版本 | 两个 IP 升级版本 | Block Design 脚本 |
| 处理器系统 | 更换整段预设配置，再恢复 15 项设置 | Block Design 脚本 |
| 外部时钟 | `PL_CLK` 从 512 MHz 改为 122.88 MHz | Block Design 脚本、`mts.xdc` |
| SYSREF | 从 8 MHz 改为 10.24 MHz | Block Design 脚本、`mts.xdc` |
| PL DDR4 | 从 64 位改为 32 位，改用板卡接口 | Block Design 脚本、约束文件 |
| LED | 重新分配引脚 | 约束文件 |
| PPS | 不再分配引脚 | 约束文件 |
| 实现流程 | 指定优化指令，增加两个前置脚本 | 工程脚本 |
| CLK104 时钟芯片 | 新增两份寄存器文件 | `mkidgen3/config/` |
| 板端软件 | 支持 `ZCU208`，放宽依赖版本 | `mkidgen3/`、`pyproject.toml` |
| 客户端脚本 | 服务器地址改为命令行参数 | `scripts/`、`tests/` |

## 一、器件、板卡与工具版本

| 项目 | RFSoC4x2 | ZCU208 |
|---|---|---|
| 器件型号 | `xczu48dr-ffvg1517-2-e` | `xczu48dr-fsvg1517-2-e` |
| 板卡定义 | `realdigital.org:rfsoc4x2:part0:1.0`，需要仓库里的板卡文件 | `xilinx.com:zcu208:part0:2.0`，Vivado 自带 |
| 脚本要求的 Vivado 版本 | 2022.1 | 2024.1 |
| 工程目录名 | `gen3_top_prj` | `gen3_top_zcu208_prj` |

## 二、IP 版本

Vivado 2024.1 不再提供下面两个旧版本，所以升级了版本。升级后没有改动它们的参数。

| IP | RFSoC4x2 | ZCU208 |
|---|---|---|
| 处理器系统 `zynq_ultra_ps_e` | 3.4 | 3.5 |
| `axi_fifo_mm_s` | 4.2 | 4.3 |

## 三、处理器系统

整段预设配置从 RFSoC4x2 的预设换成了 ZCU208 的预设，来源是 RFSoC-PYNQ 仓库 `v3.1.1` 版本的 ZCU208 基础设计。RFSoC4x2 的预设有 1006 项参数，ZCU208 的预设有 684 项，两者的参数名称和取值基本完全不同，涉及处理器端的内存、时钟和外设引脚。

ZCU208 的预设不包含 MKID 设计依赖的接口设置，替换后恢复了下面 15 项。

| 参数 | 恢复的值 | 原因 |
|---|---|---|
| `PSU__USE__M_AXI_GP1` | 1 | 设计使用 `M_AXI_HPM1_FPD` |
| `PSU__MAXIGP1__DATA_WIDTH` | 128 | 保持原来的数据宽度 |
| `PSU__MAXIGP0__DATA_WIDTH` | 32 | ZCU208 预设为 128，设计按 32 位连接 |
| `PSU__USE__M_AXI_GP2` | 0 | 设计未使用 |
| `PSU__USE__S_AXI_GP3`、`PSU__USE__S_AXI_GP4` | 0 | 设计未使用 |
| `PSU__FPGA_PL1_ENABLE`、`PSU__FPGA_PL2_ENABLE` | 0 | 设计只使用 `pl_clk0` |
| `PSU__PL_CLK1_BUF`、`PSU__PL_CLK2_BUF` | FALSE | 同上 |
| `PSU__HIGH_ADDRESS__ENABLE` | 1 | 缺少时，地址映射中的两条排除语句会报错 |
| `PSU__GPIO_EMIO_WIDTH` | 1 | 设计未使用 EMIO GPIO |
| `PSU__GPIO_EMIO__PERIPHERAL__ENABLE` | 0 | 同上 |
| `PSU__GPIO_EMIO__PERIPHERAL__IO` | `<Select>` | 同上 |
| `PSU__IRQ_P2F_LP_WDT__INT` | 0 | 设计只使用 `pl_ps_irq0` |

## 四、外部时钟

| 项目 | RFSoC4x2 | ZCU208 | 原因 |
|---|---|---|---|
| `PL_CLK` 频率 | 512 MHz | 122.88 MHz | 见下文 |
| `PL_CLK` 引脚 | AN11 | B8 | 板卡连线不同 |
| 电平标准 | LVDS | LVDS_25 | 引脚所在的引脚组类型不同 |
| 端口频率标注 | 512000000 | 122880000 | 与实际频率一致 |

ZCU208 上，`PL_CLK` 进入的是 HD 类型的引脚组，这类引脚组的差分输入最高只支持 250 MHz。在 HD 类型的引脚组上，LVDS 只能用作输入。

时钟向导随之调整，两路输出保持不变：

| 参数 | RFSoC4x2 | ZCU208 |
|---|---|---|
| 输入频率 `PRIM_IN_FREQ` | 512.000 | 122.880 |
| 输入周期 `MMCM_CLKIN1_PERIOD` | 1.953 | 8.138 |
| 倍频值 `MMCM_CLKFBOUT_MULT_F` | 6.000 | 12.500 |
| 预分频 `MMCM_DIVCLK_DIVIDE` | 2 | 1，即默认值 |
| 内部振荡器 | 1536 MHz | 1536 MHz |
| 输出 | 512 MHz 和 256 MHz | 512 MHz 和 256 MHz |

## 五、SYSREF

| 项目 | RFSoC4x2 | ZCU208 | 原因 |
|---|---|---|---|
| `PL_SYSREF` 频率 | 8 MHz | 10.24 MHz | 与采样时钟和 `PL_CLK` 保持整数分频关系 |
| 端口频率标注 | 8000000 | 10240000 | 与实际频率一致 |
| `PL_SYSREF` 引脚 | AP18 | B10 | 板卡连线不同 |
| 电平标准 | LVDS | LVDS_25 | 与 `PL_CLK` 相同 |
| 输入延时，最小值 | 2.000 ns | 8.068 ns | 采用 AMD 参考设计中给出的 ZCU208 数值 |
| 输入延时，最大值 | 2.031 ns | 8.123 ns | 同上 |

## 六、PL DDR4

| 项目 | RFSoC4x2 | ZCU208 |
|---|---|---|
| 控制器 | 一个 64 位控制器 | 两个独立的 32 位控制器，使用第一个 |
| 接口方式 | 手动指定存储器参数和引脚 | 板卡接口 `ddr4_sdram_c0` |
| 存储器型号参数 | `MT40A1G16RC-062E` | 由板卡接口提供 |
| 参考时钟端口 | `sys_clk_ddr4`，200 MHz | `default_sysclk_c0_300mhz`，300 MHz |
| 参考时钟输入 | 手动连接 | 板卡接口 `default_sysclk_c0_300mhz` |
| AXI 数据宽度 | 512 位 | 256 位，32 位存储器允许的最大值 |
| AXI 地址宽度 | 33 位 | 32 位 |
| 引脚约束 | `pl_ddr4.xdc`，116 个引脚 | 由板卡接口提供，不需要约束文件 |
| 容量 | 4 GB | 4 GB |

AXI 宽度从 512 位降到 256 位后，在互连模块和 DDR4 控制器之间新增了一个位宽转换单元 `axi_dwidth_converter_0`，把 512 位转换为 256 位。它使用 DDR4 的接口时钟和复位信号，地址映射与原来的互连模块相同。

数据位宽减半后，采集的峰值带宽约降为原来的一半。

## 七、LED

`rgbleds_6bits` 的 6 位信号改接到 ZCU208 的 LED0 至 LED5。

| 信号位 | RFSoC4x2 引脚 | ZCU208 引脚 |
|---|---|---|
| 0 | AN8 | AR19 |
| 1 | AM7 | AT17 |
| 2 | AM8 | AR17 |
| 3 | AT10 | AU19 |
| 4 | AP8 | AU20 |
| 5 | AR12 | AW21 |

电平标准从 LVCMOS18 改为 LVCMOS12，约束文件从 `rgb_leds.xdc` 改为 `firmware/zcu208/led.xdc`。

## 八、PPS 输入

| 端口 | RFSoC4x2 引脚 | ZCU208 |
|---|---|---|
| `pps_trig` | AH13 | 未分配 |
| `pps_comp` | AJ13 | 未分配 |

两个端口保留在设计中，但 ZCU208 上还没有确定它们的接法。工程脚本设置了一项规则，允许在这种状态下生成 bitstream。

## 九、工程脚本

ZCU208 使用新的工程脚本 `firmware/create_top_level_prj_zcu208.tcl`，相对原脚本的改动如下。

| 项目 | RFSoC4x2 | ZCU208 |
|---|---|---|
| 调用的 Block Design 脚本 | `bd/gen3_top.tcl` | `zcu208/gen3_top_zcu208.tcl` |
| 工程目录名 | `gen3_top_prj` | `gen3_top_zcu208_prj` |
| 器件和板卡 | 见第一节 | 见第一节 |
| 板卡文件路径 | 指向仓库里的板卡文件 | 删除，Vivado 自带 |
| 加入约束的方式 | 加入整个 `constraints/` 目录 | 逐个列出需要的文件 |
| 设计优化指令 | 未指定 | `Explore` |
| 布局指令 | 未指定 | `ExtraTimingOpt` |
| 布线前执行 | 无 | `zcu208/route_single_thread.tcl` |
| 生成 bitstream 前执行 | 无 | `zcu208/board_drc.tcl` |

说明：

- 指定设计优化和布局指令，是为了让时序收敛。只设置实现策略时，布局后的时序估计为 -0.600 ns；指定这两项指令后，最终时序全部满足。
- `route_single_thread.tcl` 把布线限制为单线程，因为多线程布线时 Vivado 会崩溃。
- `board_drc.tcl` 做三件事：允许两个 PPS 端口不分配引脚，启用 bitstream 压缩，启用过温保护。后两项原来写在约束文件里，但 Vivado 不支持在约束文件中使用那种写法，所以没有生效。

工程脚本加入的约束文件：

| 文件 | 用途 |
|---|---|
| `firmware/zcu208/mts.xdc` | `PL_CLK`、`PL_SYSREF` 及其时序约束 |
| `firmware/zcu208/led.xdc` | LED 引脚 |
| `firmware/constraints/` 下的 6 个文件 | 与板卡无关的约束，直接沿用 |

## 十、CLK104 时钟芯片

两块板的 CLK104 子卡使用的芯片相同，都是一片 LMK04828B 和两片 LMX2594，但板上的晶振和连线不同，所以寄存器文件不能通用。

ZCU208 新增了两份寄存器文件：

| 文件 | 器件 |
|---|---|
| `mkidgen3/config/ZCU208_LMK04828_4.096GSPS_MTS.txt` | LMK04828B |
| `mkidgen3/config/ZCU208_LMX2594_512.0_MTS.txt` | LMX2594 |

两份文件都以 AMD 自带的 CLK104 配置为基础修改。LMX2594 的文件有 3 个寄存器与 AMD 自带配置不同，LMK04828B 的文件有 9 个。

LMK04828B 相对 AMD 自带配置的改动：

| 寄存器 | AMD 自带配置 | ZCU208 | 含义 |
|---|---|---|---|
| R360 | 192 | 240 | 第二级锁相环的倍频值，对应内部振荡器 3072 MHz |
| R312 | 0 | 置位一位 | 内部振荡器从 VCO0 切换到 VCO1 |
| R256 | 10 | 30 | 送给 LMX2594 的参考时钟，102.4 MHz |
| R272 | 10 | 30 | 送给另一片 LMX2594 的参考时钟，102.4 MHz |
| R280 | 10 | 6 | DAC 参考时钟，512 MHz |
| R304 | 10 | 6 | ADC 参考时钟，512 MHz |
| R288 | 20 | 25 | `PL_CLK`，122.88 MHz |
| R314、R315 | 320 | 300 | SYSREF 分频值，10.24 MHz |

各路时钟的去向：

| 信号 | RFSoC4x2 | ZCU208 |
|---|---|---|
| ADC 采样时钟的入口 | 从外部端口 `adc2_clk` 进入 ADC 的 2 号通道组 | 从同样的端口进入 ADC 的 2 号通道组，该引脚连接的是 LMK04828B 的参考时钟输出 |
| DAC 采样时钟的入口 | 从外部端口 `dac2_clk` 进入 DAC 的 2 号通道组 | 从同样的端口进入 DAC 的 2 号通道组，该引脚连接的是 LMK04828B 的参考时钟输出 |
| LMX2594 的输出 | 512 MHz | 512 MHz，送入 ADC 的 1 号通道组和 DAC 的 0 号通道组，本设计未使用 |
| LMK04828B 内部振荡器 | AMD 自带配置为 2457.6 MHz | 3072 MHz |
| 10 MHz 参考 | 不适用 | 板上的晶振 |

由于采样时钟改为由 LMK04828B 的参考时钟输出提供，这两路输出必须是 512 MHz。AMD 自带配置的内部振荡器频率是 2457.6 MHz，不能分频出 512 MHz，所以改用 3072 MHz。

## 十一、板端软件

| 文件 | 改动 |
|---|---|
| `mkidgen3/drivers/rfdc.py` | 多通道同步的通道组设置原来只识别 `RFSoC4x2`，现在同时识别 `ZCU208` |
| `mkidgen3/drivers/rfdcclock.py` | 新增 ZCU208 的时钟配置分支，读取上面两份寄存器文件 |
| `pyproject.toml` | `xrfdc` 和 `xrfclk` 原来固定为 2.0 版，现在不再固定版本，以保留镜像自带的驱动 |
| `mkidgen3/server/captures.py` | 说明文字中的示例地址改为通用描述 |

运行时需要设置环境变量 `BOARD=ZCU208`，板端软件据此选择对应的分支。

时钟配置只支持 `4.096GSPS_MTS_dualloop` 这一个配置项。10 MHz 参考时钟的选择写在寄存器文件里，软件不再切换。

## 十二、客户端脚本

六个脚本原来写死了上游实验室里两台 RFSoC4x2 板子的地址，现在改为命令行参数。

| 脚本 | 参数 |
|---|---|
| `scripts/arraysetup/power_sweep_client.py` | `--url-a`、`--url-b` |
| `scripts/arraysetup/sweep_test.py` | `--url-a`、`--url-b` |
| `scripts/arraysetup/sweep_test_fridge.py` | `--url-a`、`--url-b` |
| `tests/aled_data_transfer_profile.py` | `--url` |
| `tests/feedline_client_test.py` | `--url` |
| `tests/frs_test_client.py` | `--server`、`--url-a`、`--url-b` |

地址参数在不指定时为 `localhost`。

## 十三、没有改动的部分

| 部分 | 说明 |
|---|---|
| MKID 信号处理链路的各个 IP | 全部沿用，包括 FFT、滤波器、谐振器选通和触发 |
| RFDC 的配置 | 沿用，两个板子用到的时钟端口都存在 |
| 时钟树的输出 | 512 MHz 和 256 MHz 两路时钟不变 |
| AXI 互连和地址映射 | 沿用，PL DDR4 的地址仍为 `0x500000000`，范围 4 GB |
| 中断 | 沿用 |
| `firmware/blocks/` 下的 IP | 没有重新生成，HLS 脚本中的器件仍是 `xczu28dr` |
| Vitis HLS 生成的 IP | 直接使用已有的输出文件 |
