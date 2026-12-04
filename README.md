# Driodspaces-for-marble

在红米 Note 12 Turbo（`marble`）的 Android 17 / Linux 6.6 环境中，按自己 ROM 的源码构建支持 [Droidspaces](https://github.com/ravindu644/Droidspaces-OSS) 的内核，然后运行 Linux 容器。这里发布的是**实施方案和通用检查脚本**，没有可直接刷入的镜像、厂商固件、手机分区备份、个人配置或凭据。脚本不会连接手机、刷机、切槽或重启。

## 先读：适用和不适用

- 一个已验证的案例是 **marble、PixelOS Android 17、Linux 6.6.144**。它保留了原有 root，并验证了 Rocky Linux 10.3、systemd、GNOME 和手机端本机显示。不能据此推断其他 ROM、构建号、内核分支或 root 管理器兼容。即使两个 ROM 显示同一个内核版本字符串，源码、KMI 或厂商驱动也可能不同。
- 已有 root 和 Droidspaces 内核功能是两层。案例中的定制内核在 `boot`，原有 root 来自匹配的 `vendor_boot`。你的机器可能用 `boot`、`init_boot` 或 `vendor_boot`，先查清，不要照抄分区名。
- 没有确切源码、匹配的原厂／ROM 原版镜像、可验证的回退路径，或者无法解释厂商驱动签名时，停在离线构建阶段。不关闭 AVB 或 SELinux、不改锁状态、不混刷其他构建或槽位，不拿临时启动镜像当正式刷写包。

## 给自己的 Agent

把这个 README 链接发给 Agent，再把下面这段复制给它。不要把分区备份或密钥传到公共仓库。

> 按这份 README 为我的设备做 Droidspaces 适配。先只读核实设备代号、完整 ROM 构建号、内核源码 commit/KMI、当前 A/B 槽位、root 管理器和实际补丁分区。找不到匹配项就停。先独立完成基线构建、候选构建、kABI 与签名对比并交付报告。把 ADB / Fastboot 操作另列为待批准步骤，明确将影响哪个设备和分区、回退用哪个镜像。未经我批准，不刷机、不重启、不切槽、不改验证设置，也不上传我的文件。最后分别汇报 Android、root、驱动、Droidspaces、Linux 和可选桌面的实测情况。

## 0. 先连手机，再让 Agent 做只读核对

1. **手机端由机主操作。** 在「设置 → 关于手机」连续点「版本号／Build number」约七次，解锁开发者选项；随后在「设置 → 系统 → 开发者选项」打开「USB 调试」。PixelOS 和其他 ROM 的菜单名称可能不同，可在设置内搜索。开发者选项和 USB 调试**不等于 root，也不等于解锁 Bootloader**。参见 [Android 开发者选项说明](https://developer.android.com/studio/debug/dev-options)。
2. **电脑端装官方工具。** 从 [Android SDK Platform-Tools](https://developer.android.com/tools/releases/platform-tools) 下载本机系统对应的稳定版。在 Windows 上使用同一套 `adb.exe` / `fastboot.exe`；以下命令在 Platform-Tools 目录的 PowerShell 执行，也可用已正确配置的 PATH。
3. **接线、解锁、授权。** 用可传数据的 USB 线直连电脑，不用只充电的线；保持手机解锁，在手机上核对并接受这台可信电脑的 USB 调试 RSA 提示。不要把 ADB 暴露到公网，也不需要开启无线调试。发现多台设备时只留下目标手机，或用 `-s` 明确指定；分享截图或日志前遮掉序列号。
4. **读状态，不写入。** `device` 才表示这次 ADB 连接可用；`unauthorized` 先回手机确认授权，`offline` 先重插线并检查 ADB 版本，列表为空先换数据线／端口、看设备管理器和 [Windows OEM USB 驱动说明](https://developer.android.com/studio/run/oem-usb)。Fastboot 是独立模式，ADB 通不代表 Windows 的 Fastboot 驱动也正常。只有机主另行批准进入 Bootloader 后，才在该界面用 `fastboot.exe devices` 核对；`is-userspace: yes` 表示 fastbootd，不是 Bootloader Fastboot。未识别设备或槽位不明就停。

```powershell
.\adb.exe version
.\adb.exe devices -l
# 将 demo-serial 换成刚看到的目标序列号；这些命令只读。
.\adb.exe -s demo-serial shell getprop ro.product.device
.\adb.exe -s demo-serial shell getprop ro.build.fingerprint
.\adb.exe -s demo-serial shell getprop ro.build.version.incremental
.\adb.exe -s demo-serial shell getprop ro.boot.slot_suffix
.\adb.exe -s demo-serial shell uname -r
```

**交接方式：**让一个有权限操作你这台电脑的 Agent 从这份 README 和仓库的 [`scripts/` 目录](scripts/) 开始，结合机主操作完成上述 USB 授权。仓库提供的是实施指引和通用构建辅助脚本，**没有一键安装或刷写脚本**。如果 Agent 在云端、看不到连接手机的那台电脑，只安排它做离线构建和审阅；真机步骤由机主或具备本机权限的 Agent 单独执行。

## WSL2 推荐编译路线

**Windows 负责 USB，WSL2 负责 ARM64 Android 内核交叉编译。** 实测是 **Windows x64 → Rocky Linux x86_64（WSL2）→ Android ARM64**。在 PowerShell 用 `wsl -l -v` 确认发行版是 WSL **2**；进 WSL 后用 `uname -m` 确认主机架构，下载对应**主机**的 Android Clang 预编译工具。目标架构是 `arm64`，不需要安装 ARM64 WSL，也不在手机容器里编译或替换 WSL 自身的内核。Windows 直接使用 Platform-Tools 控制 USB，本方案不依赖 USB 转发到 WSL。

- **先选 ROM 的原始构建路线。** 如果维护者提供对应 manifest、Kleaf/Bazel 目标、构建说明和工具链，把它们作为第一选择。不要拿任意 GKI 压缩包或 `defconfig` 代替设备配置。只有能复现同一配置、工具链和 ABI 输入时，才走独立 Kbuild 路线。这个案例用 Linux 版 Android Clang r510928（11368308），其 clang 版本字符串包含 `477610d4d0d988e69dbc3fae4fe86bff3f07f2b5`；这不是其他 ROM 的通用要求。
- **源码和编译输出都放 WSL 的 Linux 文件系统。** 示例 `~/marble-kernel/src`、`~/marble-kernel/out-baseline`、`~/marble-kernel/out-candidate`。不要在 `/mnt/c`、`/mnt/d` 上直接编译；构建产物和哈希核对完才复制到 Windows。[微软 WSL 文件系统说明](https://learn.microsoft.com/en-us/windows/wsl/filesystems)。
- **同一工具链，先原版后候选。** 列出主机工具和版本；确保能找到 `make`、`git`、`python3`、`bc`、`bison`、`flex`、`xz`、OpenSSL 和相应开发库，其他如 ELF、pahole、device tree 工具按 ROM 配置补齐。先在全新的基线输出目录完成未打补丁构建；候选另开输出目录，用同一 ABI 输入。如果走 Kbuild，设置 `ARCH=arm64 LLVM=1`，把固定版本的 Android Clang 和配套 LLVM 工具放到 `PATH` 前面；构建目标为 `Image modules`，并保留展开后的 `.config` 与 `Module.symvers`。**这些参数并不替代 ROM 构建入口、配置合并或符号列表生成。**
- **不要盲目开满并行。** 确认可用磁盘、内存和 CPU，再选 `-j`；排错先降低并行，保留完整日志并看第一个真实错误，不要只看最后的 `make: Error 2`。从 Windows 传长命令时，优先保存 **LF 换行**的 Bash 脚本再在 WSL 内执行，避免 PowerShell 先展开 Bash 变量。

### 这次 WSL2 实际踩到的坑

| 现象 | 实际原因和处理 |
| --- | --- |
| 手工构建缺 `abi_symbollist.raw`，首次重建列表又触发断言 | 设备配置开启了符号裁剪，Kleaf 会准备这份表；裸 Kbuild 不会替你准备。第一次只匹配到部分列表。按该提交 `BUILD.bazel` 中的 ARM64 KMI 目标重新收集通用和全部附加列表，核对 Xiaomi、Qualcomm 项都包含，再生成基线与候选共用的表。该案例输入共 36 份，**不同提交不能照抄数量或复用旧表**。不要用空表或关闭符号裁剪过关。 |
| `certs/signing_key.pem` 生成失败，OpenSSL 报 `invalid digest`；主机证书工具也有接口差异 | 这是主机工具链兼容问题，优先回到 ROM 固定的主机工具。这个案例仅把**离线诊断基线**的临时证书摘要调整为 SHA-256，并只对主机 `extract-cert.o` 使用其兼容分支；最终候选重新核对原有模块的签名与信任链，使用匹配的公开证书，不把诊断证书当发布签名。不调低系统全局密码策略、不关闭模块签名保护。 |
| `xz: command not found`，随后 `kheaders_data.tar.xz` 失败 | WSL 发行版缺少主机上的 `xz`。从发行版软件源补齐后重跑。不删内核配置来跳过这个步骤。 |

如果不能解释基线和候选出现的 CRC 差异、`task_struct` 偏移变化，或者现有厂商签名模块不再受信任，留在离线阶段，不拿手机启动来试错。

## 实施顺序

1. **确认基线。** 从你的 ROM 项目找到与本机精确 build 对应的源码、工具链与构建入口。先保存该版本的原始启动镜像和已验证可用的 root 备份，记录槽位、版本和 SHA-256。示例 [marble 源码 revision](https://github.com/tgiraud2007/android_kernel_xiaomi_sm8450-6.6/commit/c21d0d6eab690c27df16f1575d90f782116dc41b) 只供对照。案例采用 Android clang r510928（构建号 11368308），不要据此替代你的 ROM 明确指定的编译器。
2. **先编译未修改的源码。** 用 ROM 对应的构建系统合并实际 GKI 与设备配置，保留展开后的 `.config`、`Module.symvers`、ABI 符号列表、内核 release 和驱动检查结果。基线编译失败时别靠修改候选配置跳过。
3. **核对源码补丁，再启用六个选项。** 从 [Droidspaces 官方内核指南](https://github.com/ravindu644/Droidspaces-OSS/blob/main/Documentation/zh-CN/Kernel-Configuration.md) 获取与内核代际匹配的补丁。6.6 案例采用 GKI 6.12 以下的 SYSVIPC kABI padding 6/7/8 方案，并按该 ROM 的 `task_struct` 结构适配。先 `git apply --check`，再审查填充位置；不要强制套用失败的补丁，不能只改 Kconfig 不保 ABI。本仓库不重新分发上游补丁，按上游许可证和文档取用。
4. **另建候选输出。** 执行下面的脚本，生成候选配置，不会覆盖基线。按 ROM 的构建入口解析依赖（例如在独立输出目录运行 `olddefconfig`），编译后再次检查实际生效的 `.config`。
5. **做 ABI 和模块验证。** 对比结构大小与关键字段偏移、基线与候选导出 CRC、厂商模块的依赖与签名、内核 release。保留原厂商模块的信任链；不拿临时自签模块替代原模块。即使脚本通过，也不代表全部厂商模块、签名或启动兼容。
6. **单独安排设备验证。** 用匹配 ROM 的启动镜像元数据、打包和支持的签名流程。仅在支持且经机主批准时先做临时启动。确认 Android、ADB、root、SELinux、驱动后，再由机主批准正式写入并验证真实重启。如果开机失败，按已经准备好的同版回退方案处理；不要反复试刷。
7. **安装容器并复验。** 从 [Droidspaces 官方发布页](https://github.com/ravindu644/Droidspaces-OSS/releases) 选择与内核及设备兼容的稳定版，按[安卓安装指南](https://github.com/ravindu644/Droidspaces-OSS/blob/main/Documentation/Installation-Android.md)部署。先验证 Droidspaces 内核检查、独立 ARM64 根文件系统、systemd PID 1、NAT 与 DNS，再启用容器开机启动并重启验收。

```bash
bash scripts/prepare-droidspaces-kconfig.sh /path/to/kernel /path/to/baseline.config /path/to/new-candidate.config
# 用本机 ROM 的构建流程解析配置并编译后：
bash scripts/check-droidspaces-kconfig.sh /path/to/build-output/.config
python3 scripts/check-module-symvers.py /path/to/baseline/Module.symvers /path/to/candidate/Module.symvers
```

`check-module-symvers.py` 报告缺失、变更和新增。缺失或变更返回非零；新增导出也要人工复核。六个检查选项是本案例的差异检查，不是完整的 Droidspaces 需求清单，请以对应版本的运行时检查为准。

## 可选：IPv6 NAT（NAT66）

如果只需要 IPv4，跳过这节。Android 本机能用 IPv6，不代表 NAT 容器也能用；Droidspaces v7.2.0 的 NAT66 还需要 `CONFIG_IP6_NF_NAT` 和 `CONFIG_IP6_NF_TARGET_MASQUERADE`。参见[该版本的官方内核配置](https://github.com/ravindu644/Droidspaces-OSS/blob/v7.2.0/Documentation/Kernel-Configuration.md)。

1. **从已验证可启动的 Droidspaces 内核分出候选。** 保留可回退的上一版正式镜像。这个 Linux 6.6 案例保留 `CONFIG_IPV6=y`，只新增 `CONFIG_IP6_NF_NAT=y` 和 `CONFIG_IP6_NF_TARGET_MASQUERADE=y`，不顺手开启 CPU 限额、进程限额或用户命名空间。按 ROM 的流程在独立输出目录解析依赖、编译，再核对实际配置、`Module.symvers` 与原有模块签名和信任链。下面的可选检查针对这套**内建**配置，不替代 ABI 或真机验收。

   ```bash
   bash scripts/check-droidspaces-kconfig.sh /path/to/build-output/.config --ipv6-nat
   ```

2. **分别检查内核和容器。** 按前面的部署和批准流程验证手机启用新内核后，在 Android root 环境下运行 `droidspaces --json check`，确认 `ipv6_nat` 为 `1`。然后在对应容器的设置中保留 NAT 模式、关掉「禁用 IPv6」（配置为 `disable_ipv6=0`）并重启该容器。上游网络本身也要能访问 IPv6。不要把容器端口对公网开放。

3. **检查重启后仍是双栈。** 在容器内分别确认 IPv4、IPv6 默认路由，再对同一双栈 HTTPS 站点发起强制 IPv4 和 IPv6 请求。Rocky 10.3 的实测结果是两次 HTTP 200；容器刚启动、尚未收到 IPv6 路由通告时，先等几秒再重测。`ipv6_nat=1` 或出现 IPv6 地址不等于能上网。

   ```bash
   ip -4 route show default
   ip -6 route show default
   curl --noproxy "*" -4 -fIsS --connect-timeout 8 --max-time 12 https://download.rockylinux.org/pub/rocky/
   curl --noproxy "*" -6 -fIsS --connect-timeout 8 --max-time 12 https://download.rockylinux.org/pub/rocky/
   ```

**Rocky / NetworkManager 排障：**若 `nmcli device status` 显示网卡为 `connected (externally)`，但没有 IPv4 默认路由，先找出这个容器已有的有线配置，不照抄配置名或接口名。这个案例里，IPv6 路由通告先到，NetworkManager 采用了外部连接，没有启动原有配置的 IPv4 DHCP。经机主同意，把该配置设为 `ipv4.method auto` 和 `ipv6.method auto`，在容器内显式激活它；需要每次启动自动激活时，在容器内添加由 `NetworkManager.service` 启动后运行的 systemd 单次服务，调用 `nmcli --wait 20 connection up id <配置名> ifname <接口名>`。重启后确认 DHCP、IPv6 默认路由、DNS、双栈 HTTPS 和原有桌面入口都正常。不因此更改 Android 的系统网络策略或安全设置。

## 可选：手机本机 GNOME

CLI 稳定后，使用发行版软件仓库安装 GNOME Shell、PipeWire 和 GNOME Remote Desktop。用独立非 root 用户启动 headless Wayland，会话验证出画后，再配置[单用户 headless RDP](https://github.com/GNOME/gnome-remote-desktop/blob/main/docs/configuration.md)。建议将 RDP 服务放入隔离网络，仅通过 Unix socket 转接到 Android 的 `127.0.0.1`，使用随机桌面凭据和可核对的 TLS 证书。**不要**把容器 RDP 转发到 Wi-Fi、蜂窝或公网。用官方发布的安卓 RDP 客户端保存本机连接，实测桌面画面、触控和重启后是否恢复。若软件渲染崩溃，先核对 Mesa/LLVM 与 CPU 支持，不通过关闭 SELinux 来排查。桌面转接与自启由用户另行批准，脚本不自动安装系统服务。

## OTA 和更换 root 管理器

A/B OTA 可能替换下一槽的内核，也可能替换 root 所用的分区。KernelSU Next 的 OTA 安装选项只处理它实际选中的 root 分区，不会把定制 Droidspaces 内核迁到新 ROM。先核对新构建的镜像和 KMI，再分别制定 root 和内核适配方案。已完成 OTA、切槽、或改用别的 ROM／root 管理器，均重新从第 1 步核对。旧镜像不是通用恢复包。

来源：[AOSP A/B 更新](https://source.android.com/docs/core/ota/ab) · [KernelSU Next 分区选择](https://github.com/KernelSU-Next/KernelSU-Next/blob/dev/userspace/ksud/src/boot_patch.rs)。上游代码与补丁遵循其各自许可证。
