# camellia_kernel_su_next_scripts

LineageOS 24.0（Android 17，内核 4.14.357）+ KernelSU-Next（`tag340`，钉 `v3.4.0-legacy` tag，uapi 4），面向
**M2103K19C（camellia / camellian，MT6833，aarch64）** 的可复现编译打包脚本。

- WiFi / 蓝牙 / connfem 驱动**内置进 vmlinux**，不携带独立 `.ko`。
- KernelSU 管理器 APK 作为系统应用打进刷机包，刷入即装好，无需手动 `adb install`。
- 所有源码改动（内置接线、defconfig、4.14 backport、bootloop 禁用 adb_root）都已
  落在 fork 分支本身；**脚本不打任何补丁、不改一行源码、不追加 defconfig**。

---

## 1. 一键流程

在编译机上进入本脚本目录，执行**一个命令**即可完成：装依赖 → 拉取源码 → 接线
→ 准备工具链 → 编译 → 下载管理器 APK → 打包出可刷 AK3 zip。

```bash
bash one-key.sh
```

`one-key.sh` 是顶层一键入口（薄包装），内部转交 `build.sh`。默认编译目录
`~/camellia-build`，最终产物落在 `~/camellia-build/dist/`。

`build.sh` 内部阶段（对应脚本里的 `[1/9] … [9/9]`）：

| 阶段 | 动作 |
|---|---|
| 1/9  | `apt` 安装编译依赖（缺失才装，已存在则跳过） |
| 2/9  | 按 `config.sh` 固定的仓库 + 分支拉取 kernel / modules / device / AnyKernel3 / KernelSU-Next |
| 3/9  | 建立 KSU、modules、connectivity 编译接线软链（仅编译布局，不进 commit） |
| 4/9  | 准备 clang 预编译工具链（优先复用本机已有副本，否则从 AOSP 拉取） |
| 5/9  | 导出交叉编译 / LLVM 环境变量 |
| 6/9  | 生成 defconfig |
| 7/9  | 两遍法编译 `Image.gz`（warm-up → touch backport 文件 → final），再编 dtbs |
| 8/9  | 下载 KernelSU-Next 管理器 APK |
| 9/9  | 调用 `pack_ak3.sh` 组装 AK3 刷机包并生成校验和 |

> 说明：本仓库只负责脚本与文档；内核镜像、zip 等编译产物在编译机 `dist/` 下生成，
> 刷入实机验证通过后再另行分发。

## 2. 环境要求

- 编译机：x86_64 Ubuntu / Debian（可联网，走代理访问 GitHub / AOSP）。
- 工具：`git`、`sudo`（脚本用 `sudo` 装 apt 包）。
- 磁盘：编译目录含源码 + 工具链 + 产物，预留约 8–10 GB。

`build.sh [1/9]` 自动安装的 apt 依赖：

```
git make gcc flex bison bc cpio zip unzip python3
libssl-dev libc6-dev device-tree-compiler xz-utils
```

## 3. 使用方法

### 默认

```bash
bash one-key.sh
```

### 自定义编译目录 / 参数

```bash
BASE=/path/to/build PROXY=http://10.0.0.2:7890 JOBS=28 bash one-key.sh
# 或位置参数指定编译目录
bash one-key.sh /path/to/build
```

### 可覆盖的环境变量（均在 `config.sh` 内，带默认值）

| 变量 | 默认值 | 作用 |
|---|---|---|
| `BASE` | `$HOME/camellia-build` | 编译工作目录 |
| `PROXY` | `http://10.0.0.2:7890` | 下载用代理（http/https） |
| `JOBS` | `28` | 编译并发数 |
| `SUDO_PASS` | `jinmo-admin` | `sudo` 密码（`ssudo` 内使用），建议用环境变量覆盖 |
| `REPO_KERNEL` / `BRANCH_KERNEL` | 见下 | 内核 fork 地址 / 分支 |
| `REPO_MODULES` / `BRANCH_MODULES` | 见下 | connectivity modules fork 地址 / 分支 |
| `REPO_DEVICE` / `BRANCH_DEVICE` | 见下 | device tree（只读参考，不参与内核编译） |
| `REPO_KSU` / `BRANCH_KSU` | 见下 | KernelSU-Next fork 地址 / 分支 |
| `REPO_AK3` / `BRANCH_AK3` | 见下 | AnyKernel3 上游 |
| `CLANG_TREE` / `CLANG_BRANCH` / `CLANG_SUBDIR` | 见 `config.sh` | clang 预编译工具链来源 |
| `DEFCONFIG` | `camellian_gl_defconfig` | 内核 defconfig |
| `APK_URL` | v3.4.0 / 33294 release APK | 管理器 APK 下载地址 |
| `KSU_VERSION_OVERRIDE` | `33294` | 固定上报的 KSU 版本号，匹配打包的管理器 versionCode |

## 4. 产物（`$BASE/dist/`）

| 文件 | 说明 |
|---|---|
| `camellia-camellian-KSU-Next-tag340-AnyKernel3.zip` | **可刷 AK3 包（默认命名）**：内置 `Image.gz` + 管理器 APK + 部署脚本，无 `.ko` |
| `KernelSU_Next_v3.4.0_33294-release.apk` | 管理器 APK（已同时作为系统应用打进 zip） |
| `SHA256SUMS.txt` | zip 与 APK 的 SHA256 校验和 |

zip 默认名在 `pack_ak3.sh` 中定义：

```
camellia-camellian-KSU-Next-tag340-AnyKernel3.zip
```

## 5. 仓库与固定分支

脚本按下列地址 + 分支检出，**不打补丁**；改动直接来自 fork 分支：

| 组件 | 仓库 | 分支 |
|---|---|---|
| 内核 | `kawaicora/android_kernel_xiaomi_camellia` | `lineage-24.0` |
| Connectivity modules | `kawaicora/android_kernel_modules_xiaomi_camellia` | `lineage-24.0` |
| Device tree | `cristidclxvi/android_device_xiaomi_camellia`（只读，无改动） | `lineage-24.0` |
| KernelSU-Next | `kawaicora/KernelSU-Next` | `tag340`（基于 `v3.4.0-legacy` tag） |
| AnyKernel3 | `osm0sis/AnyKernel3` | `master` |

### fork 分支内承载的改动（脚本不再重复施加）

- **Kernel `lineage-24.0`**
  - defconfig：`CONFIG_KSU=y`、`CONFIG_KPROBES=y`、`CONFIG_KSU_KPROBES_HOOK=y`
  - `drivers/Kconfig`、`drivers/Makefile`：KSU 接线
  - `connectivity/Makefile`：WiFi/BT/connfem 内置（绝对 `srctree` 路径、vendor 软链布局、BT combo 标志）
  - `fs/internal.h`、`fs/namespace.c`、`include/linux/seccomp.h`：4.14 umount / seccomp backport
- **Modules `lineage-24.0`**
  - BT wmt Makefile 内置分支；`stp_uart.c` / `gl_kal.c` 符号去冲突（降 `static`）；connfem Kbuild 内置分支
- **KernelSU-Next `tag340`**（基线钉 `v3.4.0-legacy` tag，uapi 4，与 33294 管理器配套；不跟随分支顶端超前提交）
  - `core/init.c`：禁用 `ksu_adb_root_init()/exit()`。adb_root handler 在 execve 原子上下文
    调用可睡眠的 `kern_path()`，在本 4.14 树上触发 “scheduling while atomic” 导致重启（bootloop）。
    禁用后 `su` root 仍可用；adbd 不被 KSU 预先 root。
  - `sulog/event.c`：保留上游 legacy（`<4.19` 类型安全 boottime helper），不做本地改动。

## 6. 刷机包部署脚本做了什么

`templates/anykernel.sh`（AK3 部署脚本，刷入时在 recovery 环境执行）：

1. **只替换 boot 内核**：解包当前 boot，替换 `Image.gz`，dtb / ramdisk 沿用当前 boot，重打包写入当前槽位。
2. **清理 vendor 残留旧模块**：内置驱动对应的原厂 `.ko`（CRC 绑定旧内核，insmod 会与内置驱动
   冲突或报 Unknown symbol）被删除，并修剪 `modules.dep` 中对它们的引用。
   - 内置对应：`wmt_drv.ko` `connfem.ko` `wmt_chrdev_wifi.ko` `wlan_drv_gen4m.ko` `bt_drv_connac1x.ko`
   - 连带死模块：`fmradio_drv_mt6631_6635.ko` `gps_drv.ko`
3. **部署管理器为系统应用**：把 zip 内 `product/app/KernelSU/manager.apk` 写到
   `/product/app/KernelSU/`，设权限与 SELinux 上下文，首启即为系统应用。

本模式不打包任何独立 `.ko`；connectivity 由内置 initcall 起来。

## 7. 文件清单

| 文件 | 职责 |
|---|---|
| `one-key.sh` | 顶层一键入口：前置检查 + 默认参数，转交 `build.sh` |
| `config.sh` | 仓库 / 分支 / 工具链 / 编译选项（环境变量可覆盖） |
| `build.sh` | 构建主流程：装依赖 → 拉分支 → 接线 → 编译 → 调用打包 |
| `pack_ak3.sh` | 组装 AK3 zip、放 APK、生成校验和 |
| `templates/anykernel.sh` | AK3 部署脚本（vendor 旧模块清理 + 系统 APK 部署） |

## 8. 刷机与验证（编译产物生成之后）

1. 编译完成后取 `dist/camellia-camellian-KSU-Next-tag340-AnyKernel3.zip`。
2. 在已解锁 BL、当前为 A/B 设备的机上，通过 recovery sideload 或 AK3 刷入当前槽位。
3. 首启后核对：`uname -a` 内核版本、KSU 管理器状态、WiFi 联网、蓝牙鼠标可用、无 bootloop。

## 9. 注意事项 / 排错

- **版本 / uapi 匹配**：`tag340` 钉在 `v3.4.0-legacy` tag（uapi 4），与打包的 33294 管理器配套；
  `KSU_VERSION_OVERRIDE=33294` 必须与 APK versionCode 一致，否则管理器会拒绝内核。
  不要跟随 `legacy` 分支顶端——其后合入的 preinit 提交把 uapi 抬到 6，旧管理器握手会判“版本过低”。
  按提交数算出的版本会漂移，因此固定覆盖。
- **代理**：拉取 GitHub / AOSP 走 `PROXY`；直连环境可置空 `PROXY=`。
- **sudo**：仅装 apt 包阶段需要；密码用 `SUDO_PASS` 传入，不在脚本里写死到全局。
- **不支持独立 `.ko` 路线**：`pack_ak3.sh` 在校验 `BUILTIN=1`，非内置模式直接报错退出。
- **device tree** 仅作参考克隆，不参与内核 `Image.gz` 编译。
