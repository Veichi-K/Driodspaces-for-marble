# Driodspaces-for-marble

在红米 Note 12 Turbo（`marble`）的 Android 17 / Linux 6.6 环境中，按自己 ROM 的源码构建支持 [Droidspaces](https://github.com/ravindu644/Droidspaces-OSS) 的内核，然后运行 Linux 容器。这里发布的是**实施方案和通用检查脚本**，没有可直接刷入的镜像、厂商固件、手机分区备份、个人配置或凭据。脚本不会连接手机、刷机、切槽或重启。

## 先读：适用和不适用

- 一个已验证的案例是 **marble、PixelOS Android 17、Linux 6.6.144**。它保留了原有 root，并验证了 Rocky Linux 10.3、systemd、GNOME 和手机端本机显示。不能据此推断其他 ROM、构建号、内核分支或 root 管理器兼容。即使两个 ROM 显示同一个内核版本字符串，源码、KMI 或厂商驱动也可能不同。
- 已有 root 和 Droidspaces 内核功能是两层。案例中的定制内核在 `boot`，原有 root 来自匹配的 `vendor_boot`。你的机器可能用 `boot`、`init_boot` 或 `vendor_boot`，先查清，不要照抄分区名。
- 没有确切源码、匹配的原厂／ROM 原版镜像、可验证的回退路径，或者无法解释厂商驱动签名时，停在离线构建阶段。不关闭 AVB 或 SELinux、不改锁状态、不混刷其他构建或槽位，不拿临时启动镜像当正式刷写包。

## 给自己的 Agent

把这个 README 链接发给 Agent，再把下面这段复制给它。不要把分区备份或密钥传到公共仓库。

> 按这份 README 为我的设备做 Droidspaces 适配。先只读核实设备代号、完整 ROM 构建号、内核源码 commit/KMI、当前 A/B 槽位、root 管理器和实际补丁分区。找不到匹配项就停。先独立完成基线构建、候选构建、kABI 与签名对比并交付报告。把 ADB / Fastboot 操作另列为待批准步骤，明确将影响哪个设备和分区、回退用哪个镜像。未经我批准，不刷机、不重启、不切槽、不改验证设置，也不上传我的文件。最后分别汇报 Android、root、驱动、Droidspaces、Linux 和可选桌面的实测情况。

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

## 可选：手机本机 GNOME

CLI 稳定后，使用发行版软件仓库安装 GNOME Shell、PipeWire 和 GNOME Remote Desktop。用独立非 root 用户启动 headless Wayland，会话验证出画后，再配置[单用户 headless RDP](https://github.com/GNOME/gnome-remote-desktop/blob/main/docs/configuration.md)。建议将 RDP 服务放入隔离网络，仅通过 Unix socket 转接到 Android 的 `127.0.0.1`，使用随机桌面凭据和可核对的 TLS 证书。**不要**把容器 RDP 转发到 Wi-Fi、蜂窝或公网。用官方发布的安卓 RDP 客户端保存本机连接，实测桌面画面、触控和重启后是否恢复。若软件渲染崩溃，先核对 Mesa/LLVM 与 CPU 支持，不通过关闭 SELinux 来排查。桌面转接与自启由用户另行批准，脚本不自动安装系统服务。

## OTA 和更换 root 管理器

A/B OTA 可能替换下一槽的内核，也可能替换 root 所用的分区。KernelSU Next 的 OTA 安装选项只处理它实际选中的 root 分区，不会把定制 Droidspaces 内核迁到新 ROM。先核对新构建的镜像和 KMI，再分别制定 root 和内核适配方案。已完成 OTA、切槽、或改用别的 ROM／root 管理器，均重新从第 1 步核对。旧镜像不是通用恢复包。

来源：[AOSP A/B 更新](https://source.android.com/docs/core/ota/ab) · [KernelSU Next 分区选择](https://github.com/KernelSU-Next/KernelSU-Next/blob/dev/userspace/ksud/src/boot_patch.rs)。上游代码与补丁遵循其各自许可证。
