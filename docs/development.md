# 开发进度与使用说明

本文件说明 MKIDGen3 移植到 ZCU208 的进度、各部分脚本的使用方法，以及上板验证的步骤。相对上游 RFSoC4x2 版本的具体改动见 [porting-changes.md](porting-changes.md)。

## 进度总览

| 模块 | 状态 | 验证程度 |
|---|---|---|
| Block Design 脚本 | 完成 | 通过 Vivado 2024.1 的加载和验证 |
| 工程脚本 | 完成 | 完整运行过一次，综合、实现和 bitstream 生成约需 4 小时 |
| bitstream | 完成 | 时序全部满足，512 MHz 时钟域的裕量为 0 |
| CLK104 时钟寄存器文件 | 完成 | 两份文件已生成，并与其他配置逐个寄存器比较；尚未在板上验证 |
| 板端软件 | 完成 | 通过语法检查和替身测试；尚未在板上运行 |
| 客户端脚本 | 完成 | 服务器地址改为命令行参数，参数解析已验证 |
| 上板验证 | 未开始 | 需要开发板 |
| PPS 输入引脚 | 未完成 | `pps_trig` 和 `pps_comp` 没有分配引脚 |

## 目录与文件

| 路径 | 内容 |
|---|---|
| `mkidgen3/` | 板端和主机端 Python 软件包 |
| `mkidgen3/config/` | CLK104 时钟寄存器文件，以 `ZCU208_` 开头的两份用于本开发板 |
| `firmware/zcu208/` | ZCU208 版 Block Design 脚本、约束、辅助脚本和预生成的 bitstream |
| `firmware/create_top_level_prj_zcu208.tcl` | ZCU208 版工程脚本 |
| `firmware/constraints/` | 与板卡无关的约束，ZCU208 工程也在使用 |
| `firmware/blocks/` | 各个 IP 核，其中部分由 Vitis HLS 生成 |
| `firmware/tests/` | 测试用的设计，面向 `xczu28dr` 器件 |
| `scripts/`、`tests/` | 客户端脚本和测试脚本 |
| `notebooks/` | 实验材料 |
| `config/etc/udev/rules.d/` | IF 控制板的设备规则 |
| `archive/rfsoc4x2/` | 只适用于 RFSoC4x2 的文件，见其中的说明 |

## 构建 bitstream

1. 执行 Vivado 2024.1 的环境设置脚本，然后进入 `firmware` 目录。

2. 创建工程，二选一：

   ```bash
   make gen3_top
   ```

   ```bash
   vivado -mode batch -source create_top_level_prj_zcu208.tcl
   ```

   工程目录为 `firmware/gen3_top_zcu208_prj/`。

3. 运行实现并生成 bitstream：

   ```bash
   open_project gen3_top_zcu208_prj/gen3_top_zcu208_prj.xpr
   launch_runs impl_1 -to_step write_bitstream -jobs 8
   wait_on_run impl_1
   ```

4. 取出生成的文件：

   | 文件 | 位置 |
   |---|---|
   | bitstream | `gen3_top_zcu208_prj/gen3_top_zcu208_prj.runs/impl_1/gen3_top_wrapper.bit` |
   | 硬件描述文件 | `gen3_top_zcu208_prj/gen3_top_zcu208_prj.gen/sources_1/bd/gen3_top/hw_handoff/gen3_top.hwh` |

预生成的文件是 `firmware/zcu208/gen3_top_zcu208.bit` 和 `firmware/zcu208/gen3_top_zcu208.hwh`，可以直接使用。

注意事项：

- 工程目录的路径不能太长，Windows 限制路径长度为 260 个字符，路径过长会导致综合失败。
- 布线必须使用单线程，多线程布线时 Vivado 会崩溃。工程脚本已设置在布线前切换为单线程。
- 两个 PPS 端口没有分配引脚，工程脚本已设置允许在这种情况下生成 bitstream。

## 板端部署

以下步骤尚未在板上验证。

1. 把 PYNQ 3.1.1 的 ZCU208 镜像写入 SD 卡，并启动开发板。

2. 把仓库复制到开发板上，安装软件：

   ```bash
   sudo pip install -e '.[server,plotting]'
   ```

3. 如果使用 IF 控制板，安装设备规则：

   ```bash
   sudo cp config/etc/udev/rules.d/99-ifboard.rules /etc/udev/rules.d/
   sudo udevadm control --reload-rules && sudo udevadm trigger
   ```

4. 把 bitstream 和硬件描述文件复制到开发板上，两个文件的主体文件名必须相同。

5. 设置环境变量：

   ```bash
   export BOARD=ZCU208
   export XILINX_XRT=/usr
   ```

6. 启动读出服务：

   ```bash
   sudo -E python -m mkidgen3.server.feedline_server -b /home/xilinx/gen3_top_zcu208.bit --iv
   ```

读出服务的参数：

| 参数 | 默认值 | 说明 |
|---|---|---|
| `-b`、`--bitstream` | `/home/xilinx/gen3_top_final.bit` | bitstream 文件的路径 |
| `-p`、`--port` | 8888 | 命令端口 |
| `--cap_port` | 8889 | 采集数据端口 |
| `--sta_port` | 8890 | 状态端口 |
| `--if` | `/dev/ifboard` | IF 控制板的设备文件 |
| `--iv` | 不启用 | 跳过 FPGA 驱动版本检查 |

## 上板验证清单

| 顺序 | 检查内容 | 通过标准 |
|---|---|---|
| 1 | CLK104 锁定 | 时钟配置后，CLK104 上的锁定指示灯点亮 |
| 2 | 采样时钟 | ADC 的 2 号通道组和 DAC 的 2 号通道组收到 512 MHz 时钟 |
| 3 | PL DDR4 | 加载 bitstream 后校准完成 |
| 4 | 多通道同步 | ADC 和 DAC 的各通道组同步成功 |
| 5 | 环回 | DAC 回环到 ADC，采集到的数据与发送的波形一致 |
| 6 | 谐振器读出 | 接入中频链路后能读出谐振器 |

第 1 步或第 2 步不通过时，先检查 `mkidgen3/config/` 下两份时钟寄存器文件的设置。

## 时钟配置

CLK104 子卡上的 LMK04828B 使用 3072 MHz 的内部振荡器，参考时钟来自板上的晶振。

| 信号 | 频率 | 去向 |
|---|---|---|
| `PL_CLK` | 122.88 MHz | FPGA 的 B8 引脚 |
| `PL_SYSREF` | 10.24 MHz | FPGA 的 B10 引脚 |
| ADC 参考时钟 | 512 MHz | ADC 的 2 号通道组 |
| DAC 参考时钟 | 512 MHz | DAC 的 2 号通道组 |
| LMX2594 参考时钟 | 102.4 MHz | 两片 LMX2594 |
| LMX2594 输出 | 512 MHz | ADC 的 1 号通道组和 DAC 的 0 号通道组，本设计未使用 |

时钟配置使用的配置项名称是 `4.096GSPS_MTS_dualloop`。

需要修改时钟设置时，用 TI TICS Pro 修改寄存器文件：

| 文件 | 器件 | 修改要点 |
|---|---|---|
| `ZCU208_LMK04828_4.096GSPS_MTS.txt` | LMK04828B | 内部振荡器选 VCO1，频率 3072 MHz，倍频值 240 |
| `ZCU208_LMX2594_512.0_MTS.txt` | LMX2594 | 输入 102.4 MHz，输出 512 MHz，整数模式 |

修改后导出为文本文件，文件名保持不变，放回 `mkidgen3/config/`。

## 脚本使用说明

### 固件脚本

| 脚本 | 用途 | 使用方法 |
|---|---|---|
| `firmware/create_top_level_prj_zcu208.tcl` | 创建 ZCU208 工程 | 在 `firmware` 目录下用 Vivado 运行，见“构建 bitstream” |
| `firmware/zcu208/gen3_top_zcu208.tcl` | ZCU208 版 Block Design | 由工程脚本调用，不单独运行 |
| `firmware/zcu208/mts.xdc` | `PL_CLK`、`PL_SYSREF` 和 PPS 的约束 | 由工程脚本加入工程 |
| `firmware/zcu208/led.xdc` | LED 引脚的约束 | 由工程脚本加入工程 |
| `firmware/zcu208/board_drc.tcl` | 生成 bitstream 前的设置 | 由工程脚本自动执行 |
| `firmware/zcu208/route_single_thread.tcl` | 布线前切换为单线程 | 由工程脚本自动执行 |
| `firmware/blocks/<IP 名称>/script.tcl` | 用 Vitis HLS 重新生成 IP | 在对应 IP 目录下用 `vitis_hls` 运行；脚本中的器件仍是 `xczu28dr`，没有为 ZCU208 重新运行过 |
| `firmware/Makefile` | 构建入口 | `make gen3_top` 创建 ZCU208 工程；其余目标构建的是面向 `xczu28dr` 的测试设计 |

### 板端服务

| 入口 | 用途 |
|---|---|
| `python -m mkidgen3.server.feedline_server` | 读出服务，在开发板上运行 |

### 客户端脚本

客户端通过 `FRSClient` 连接读出服务，默认端口为 8888、8889 和 8890：

```python
from mkidgen3.server.captures import FRSClient
server = FRSClient(url='<开发板地址>', command_port=8888, data_port=8889, status_port=8890)
```

| 脚本 | 用途 | 参数 |
|---|---|---|
| `scripts/arraysetup/power_sweep_client.py` | 功率扫描 | `--url-a`、`--url-b` |
| `scripts/arraysetup/sweep_test.py` | 扫频测试 | `--url-a`、`--url-b` |
| `scripts/arraysetup/sweep_test_fridge.py` | 扫频测试，用于低温环境 | `--url-a`、`--url-b` |
| `tests/aled_data_transfer_profile.py` | 大数据量采集测试 | `--url` |
| `tests/frs_test_client.py` | 多种采集类型的测试 | `--server`、`--url-a`、`--url-b` |
| `tests/feedline_client_test.py` | 采集任务测试 | `--url` |

地址参数在不指定时为 `localhost`。示例：

```bash
python scripts/arraysetup/sweep_test.py --url-a 192.168.1.10 --url-b 192.168.1.11
python tests/frs_test_client.py --server b --url-b 192.168.1.11
```

这些脚本解析参数之后的逻辑需要在开发板上运行才能验证。

### 不需要连接开发板的脚本

| 脚本 | 用途 |
|---|---|
| `tests/feedline_config_manager_test.py` | 测试读出配置的生成和保存 |
| `tests/wvfm_gen_test.py` | 测试波形生成 |
| `scripts/hls_tests/resonator_ddc_check.py` | 检查 HLS 仿真结果 |

### 其他上游脚本

| 脚本 | 说明 |
|---|---|
| `scripts/arraysetup/functional_script.py`、`loop_script.py`、`mkidtesting.py`、`validation.py` | 上游的早期测试脚本，写死了一个旧测试用 bitstream 的路径，使用前需要修改 |
| `scripts/arraysetup/theoretical_script.py` | 上游的阵列设置流程脚本 |
| `scripts/debug_test.py` | 加载指定 bitstream 的简单测试 |
| `scripts/dummy_photon_waveform_maker.py` | 生成模拟的光子波形，需要 `mkidanalysis` 软件包 |

### 实验材料

`notebooks/` 下的实验材料都是为 RFSoC4x2 编写的，尚未在 ZCU208 上运行，使用前需要检查其中的 bitstream 路径。

| 类别 | 文件 |
|---|---|
| 射频数据转换器与环回 | `RFDC_Loopback_Capture_Spectrum`、`RFDC_SFDR_Studies`、`IQ_Capture_Loopback`、`FCCM22_Demo`、`G3_Paper_Data_Figures_RFDC_Loopback` |
| 采集与处理链验证 | `OPFB_Test`、`OPFB_Test_Capture_Roll_Test`、`captest`、`iqtest`、`reschan_test`、`test_phasematch`、`Phasetest Testing`、`PhotonPipeVerification`、`PhotonPipeFullVerification`、`Photon_Postage_Test_V4` |
| 光子触发 | `Streaming_Photon_Trigger_Test` |
| 多通道同步 | `MTSVerification` |
| 片上 DDS | `PL_DDS_Test_ADC_Downconversion`、`PL_DDS_Test_DAC_Upconversion`、`PL_DDS_UpDownConversion` |
| 回读与仿真 | `loop_readout`、`MKID_Loop_Sim` |
| 其他 | `ADC_Capture_Anritsu_Test`、`Deli_CleanTest`、`fridge_elson_test_notebook`、`G3_Paper_Data_Figures`、`GoogleSeminar`、`old/` |

## 已知问题与待办

| 事项 | 说明 |
|---|---|
| 时序没有余量 | 512 MHz 时钟域的裕量是 0，修改设计后需要重新检查时序 |
| 板端软件未上板运行 | 软件用到了 PYNQ 的内部接口，实际运行可能报错 |
| 第二级锁相环未验证 | LMK04828B 的内部振荡器与 AMD 自带配置选用的不同，需要确认锁定且稳定 |
| PPS 输入未分配引脚 | 需要确定 PPS 信号接到哪个接口 |
| `tests/feedline_client_test.py` 无法运行 | 它导入的 `PowerSweepJob` 在软件包中不存在，需要补上定义或去掉这个导入 |
| 信号发生器地址写死 | `mkidgen3/equipment_drivers/anritsu.py` 中的地址是上游实验室的地址 |
| 测试设计不适用于 ZCU208 | `firmware/tests/` 下的设计面向 `xczu28dr` 器件 |
| 默认 bitstream 路径 | 读出服务默认读取 `/home/xilinx/gen3_top_final.bit`，需要用 `-b` 指定实际路径 |
