# 上板操作指南

本指南说明 ZCU208 开发板从启动到完成第一次采集的操作步骤。所有步骤都还没有在板上实际执行过，实际输出可能与文中描述不完全一致，遇到问题时以终端里的报错信息为准。

## 需要的物品

| 物品 | 用途 |
|---|---|
| ZCU208 开发板及电源 | 主硬件 |
| Micro SD 卡 | 存放系统镜像，建议 16 GB 以上 |
| 网线 | 连接开发板与电脑，或连接到同一个局域网 |
| 读卡器 | 把镜像写入 SD 卡 |
| CLK104 时钟子卡 | 提供 ADC、DAC 和 FPGA 的时钟，套件自带 |
| XM650 环回子卡 | DAC 到 ADC 的环回测试使用，套件自带 |

## 第一步：准备系统镜像

1. 从 [PYNQ 官网](https://www.pynq.io/) 下载 ZCU208 的 3.1.1 版镜像。
2. 用写镜像工具把镜像写入 SD 卡。
3. 把 SD 卡插入开发板，连接网线和电源，然后开机。

## 第二步：连接开发板

1. 在浏览器中打开 `http://<开发板地址>:9090`，确认页面能打开。
2. 开发板地址可以在路由器的管理页面中查找，也可以连接开发板的串口查看启动信息。
3. 在电脑上用 SSH 登录开发板：

   ```bash
   ssh xilinx@<开发板地址>
   ```

   PYNQ 镜像默认的用户名和密码都是 `xilinx`。

## 第三步：安装软件

以下命令都在开发板上执行。

1. 把本仓库复制到开发板上。

2. 安装软件：

   ```bash
   cd MKID-ZCU208
   sudo pip install -e '.[server,plotting]'
   ```

3. 设置环境变量：

   ```bash
   export BOARD=ZCU208
   export XILINX_XRT=/usr
   ```

## 第四步：复制 bitstream

把 `firmware/zcu208/` 下的两个文件复制到开发板的 `/home/xilinx/` 目录：

| 文件 | 说明 |
|---|---|
| `gen3_top_zcu208.bit` | bitstream |
| `gen3_top_zcu208.hwh` | 硬件描述文件 |

两个文件的主体文件名必须相同。

## 第五步：启动读出服务

```bash
cd MKID-ZCU208
sudo -E python -m mkidgen3.server.feedline_server -b /home/xilinx/gen3_top_zcu208.bit --iv
```

| 参数 | 作用 |
|---|---|
| `-b` | 指定 bitstream 文件的路径 |
| `--iv` | 跳过 FPGA 驱动版本检查 |
| `-E` | 让 `sudo` 保留上一步设置的环境变量 |

服务启动后依次做三件事：

1. 向 CLK104 写入时钟配置。
2. 读取硬件描述文件。
3. 开始等待客户端的指令。

服务就绪后，终端里会出现下面两行：

```text
Publishing capture data to tcp://*:8889
Accepting commands on tcp://*:8888
```

按 `Ctrl+C` 可以停止服务。

## 第六步：检查时钟

1. 查看 CLK104 子卡上的锁定指示灯。时钟芯片锁定后，指示灯点亮。

2. IF 控制板用于设置本振频率和衰减。服务启动时不会连接它，所以没有连接 IF 控制板也能启动服务。第一个采集任务不需要它。

## 第七步：提交第一个采集任务

保持读出服务运行，在开发板上再打开一个终端，登录并设置环境变量，然后进入 Python 交互式环境：

```bash
cd MKID-ZCU208
sudo -E python
```

提交任务：

```python
from mkidgen3.server.captures import FRSClient, CaptureRequest, CaptureJob
from mkidgen3.server.feedline_config import FeedlineConfig

server = FRSClient(url='localhost', command_port=8888, data_port=8889, status_port=8890)

# 采集 1024 个采样点，数据取自 ADC 原始输出
job = CaptureJob(CaptureRequest(1024, 'adc', FeedlineConfig(), server))
job.submit()

print(job.status())            # 查看状态
data = job.data(timeout=60)    # 取回数据
print(data)                    # 查看数据
```

第一个采集任务提交后，服务才会把 bitstream 加载到 FPGA，并执行多通道同步，所以第一次采集需要的时间比后续的长。

仓库里的 `tests/frs_test_client.py` 和 `scripts/arraysetup/` 下的脚本也可以提交采集任务，但它们的配置里包含 IF 控制板的设置，需要连接 IF 控制板。

## 第八步：查看结果

| 查看内容 | 方法 |
|---|---|
| 服务运行情况 | 启动服务的终端里的日志 |
| 采集任务的状态 | `job.status()`，正常时依次显示已建立、采集中、完成 |
| 采集到的数据 | `job.data()` 返回的数值数组 |

用 matplotlib 画图：

```python
import matplotlib.pyplot as plt
plt.plot(data[:200])
plt.show()
```

在 SSH 终端里无法直接显示图形，需要先把数据保存成文件，再复制到电脑上查看：

```python
import numpy as np
np.save('/home/xilinx/capture.npy', data)
```

## 第九步：检查各通道组的状态

先停止读出服务，再运行下面的代码。不要在读出服务运行时运行，否则会有两个程序同时控制 FPGA。

```python
import pynq
ol = pynq.Overlay('/home/xilinx/gen3_top_zcu208.bit')
ol.rfdc.rfdc_status(tell=True)
```

输出中列出了每个通道组的状态。数值的含义需要查阅 RFDC 的手册。

## 可选：环回测试

DAC 到 ADC 的环回测试需要把 XM650 环回子卡安装到开发板上，环回子卡把 DAC 的输出接到 ADC 的输入。测试步骤：

1. 关闭开发板电源，安装环回子卡。
2. 启动读出服务，提交采集任务，同时让 DAC 输出一个波形。
3. 采集 ADC 的数据，检查是否与 DAC 输出的波形一致。

仓库里 `notebooks/` 下的 `RFDC_Loopback_Capture_Spectrum`、`IQ_Capture_Loopback` 等实验材料可作为参考。它们是为 RFSoC4x2 编写的，使用前需要修改其中的 bitstream 路径。

## 可选：在网页编程环境中直接访问硬件

除了启动读出服务，还可以在网页编程环境里直接访问硬件。这种方式适合上板后的初步检查、查看波形和画图，数据会直接返回到笔记本里。

### 不在笔记本里启动读出服务

读出服务应该在 SSH 终端里启动，不要在笔记本的单元格里启动：

- 读出服务是一个无限循环，在单元格里启动后，这个单元格会一直显示运行中，无法再执行其他单元格。
- 服务启动时会检查是否在网页编程环境中运行，原本的设计是拒绝启动。这项检查在代码里被关闭了，所以现在不会拦截。
- 读出服务和笔记本同时控制硬件，可能互相干扰。

### 操作步骤

1. 停止读出服务（如果它在运行）。

2. 在浏览器中打开 `http://<开发板地址>:9090`，新建一个笔记本。

3. 在单元格里依次运行下面的代码。这段代码依据现有代码整理，尚未在板上验证。

   ```python
   import os
   os.environ['BOARD'] = 'ZCU208'
   os.environ['XILINX_XRT'] = '/usr'

   import mkidgen3.drivers.rfdcclock
   from pynq import Overlay

   # 向 CLK104 写入时钟配置
   mkidgen3.drivers.rfdcclock.configure('4.096GSPS_MTS_dualloop')

   # 加载 bitstream
   ol = Overlay('/home/xilinx/gen3_top_zcu208.bit', ignore_version=True)

   # 采集 IQ 数据
   data = ol.capture.capture_iq(1024, 'all', tap_location='rawiq')
   print(data.shape)

   # 画图
   import matplotlib.pyplot as plt
   plt.plot(data[:200].real)
   plt.show()
   ```

### 这段代码没有包含的步骤

这段代码只用于最初的上板检查，还不完整。下面三项由读出服务负责，直接访问硬件时需要另外配置：

- 启用多通道同步。
- 设置 DAC 的输出波形。
- 配置谐振器选通和触发。

上游的实验材料 `notebooks/` 是为 RFSoC4x2 编写的，展示了完整的配置流程，可以参考其中的做法。使用前需要修改里面的 bitstream 路径。

### 两种方式怎么选

| 场景 | 推荐方式 |
|---|---|
| 上板后的初步检查、查看波形、画图 | 在网页编程环境里直接访问硬件 |
| 长时间运行、用脚本批量采集 | 在 SSH 终端里启动读出服务 |

两种方式不要同时使用。

## 常见问题

| 现象 | 可能的原因 | 处理方法 |
|---|---|---|
| 服务启动时报找不到文件，文件名以 `ZCU208_` 开头 | 时钟寄存器文件缺失 | 确认 `mkidgen3/config/` 下有两份以 `ZCU208_` 开头的文件 |
| 服务启动时报不支持的开发板名称 | 环境变量 `BOARD` 没有设置 | 执行 `export BOARD=ZCU208`，并用 `sudo -E` 启动服务 |
| CLK104 的锁定指示灯不亮 | 时钟配置与硬件不匹配 | 检查 CLK104 是否插好，并反馈终端日志 |
| 加载 bitstream 时报错 | 文件缺失或两个文件名不一致 | 确认 `/home/xilinx/` 下的两个文件名 |
| 采集任务的状态长时间不变 | 采集请求没有完成 | 查看服务终端的日志 |
| 取数据时超时 | 数据没有返回 | 查看服务终端的日志，确认采集任务是否完成 |
| 在笔记本的单元格里启动读出服务后，单元格一直显示运行中 | 读出服务是无限循环，会一直占用这个单元格 | 停止这个单元格，改为在 SSH 终端里启动服务，或者在笔记本里直接访问硬件 |
