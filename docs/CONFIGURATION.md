# 小熊记账本 - 项目配置与构建指南

## 项目概述

小熊记账本是一个基于 Flutter 开发的 Android 记账应用，当前 UI 基线为 `Luminous Finance` 玻璃态设计系统。

当前版本：`v1.4.2`
当前应用版本号来源：`pubspec.yaml` 中的 `version: 1.4.2+17`

## 核心能力

- 账单记录、分类、心情、图片附件
- AI 对话记账与语音输入
- 多账本管理与统计分析
- 年度总结、预算、心愿罐、消费地图
- 自动记账：监听支付宝/银行卡通知，识别后跳转记账页确认
- 本地 SQLite 存储，支持完整数据导入导出

## 自定义标签（v1.4.2）

- 在记账页点击「标签」打开底部编辑弹窗，新增、删除或选择当前账本的最近标签。
- 每笔最多 10 个标签，新输入的单个标签最多 40 个字符；手动输入可用中英文逗号、顿号、分号或空白分隔。前导 `#` 自动去除，内部 `#`（如 `C#`）保留。历史标签原文不截断。
- 弹窗「完成」自动接收尚未回车的输入，超出容量会保留草稿并提示；取消、返回或下滑关闭不改变原标签。确认后仍需保存账单。
- 账单搜索支持 `出差` 和 `#出差`，并可与原有分类、金额和收支筛选组合。
- 编辑账单使用原账本；新增表单固定到打开时的账本，历史建议与保存目标保持一致。历史建议按账单日期倒序、每批 50 条读取，最多收集 18 个候选，界面最多展示 8 个未选候选。
- 不修改数据库结构，沿用 `records.tags` 逗号分隔格式；不批量改写旧数据。

## 环境要求

- Flutter SDK 3.47+
- Dart SDK 3.0.0+（`pubspec.yaml` 约束 `>=3.0.0 <4.0.0`）
- Android SDK API 21-36
- JDK 17
- Gradle 9.2.0
- AGP 9.0.1 / Kotlin 2.3.20

项目仅支持 Android，不构建 iOS。

## API 密钥配置

本项目使用多个第三方 API，密钥统一配置在 `lib/config/api_keys.dart`。

### 配置步骤

```bash
cp lib/config/api_keys.dart.template lib/config/api_keys.dart
```

然后编辑 `lib/config/api_keys.dart`，填入以下内容：

| 服务 | 用途 | 申请地址 |
|------|------|---------|
| 高德地图 | 地图定位、反向地理编码 | https://console.amap.com/ |
| 大模型（GLM/通义/DeepSeek） | AI 智能记账解析 | 见模板文件说明 |
| 百度语音 | 语音输入识别 | https://console.bce.baidu.com/ |

说明：

- `lib/config/api_keys.dart` 已在 `.gitignore` 中忽略
- 模板文件会保留在仓库中，真实密钥只保存在本地

## Android 构建规则

当前项目构建规则以 `android/app/build.gradle` 为准：

- release 构建走本地签名配置（`key.properties`）
- `android/app/build.gradle` 中**不写** `splits.abi`，也不写 `minifyEnabled` / `proguardFiles`
- 上述项全部由 Flutter Gradle 插件在构建期注入，手写会与插件配置冲突（AGP 8.11+ 报 `Conflicting configuration`）

关键配置如下：

- `compileSdk 36`
- `minSdk 21`（`flutter.minSdkVersion`）
- `targetSdk 36`
- `coreLibraryDesugaringEnabled true`
- AGP 9 新 DSL：顶层 `kotlin { compilerOptions { jvmTarget = JVM_17 } }`（`android.kotlinOptions` 已移除）

### 代码压缩与 R8 规则接线

Flutter Gradle 插件（`FlutterPlugin.kt`）在 release 构建时自动完成：

```kotlin
releaseBuildType.isMinifyEnabled = true
releaseBuildType.isShrinkResources = ...
releaseBuildType.proguardFiles.add(getDefaultProguardFile("proguard-android-optimize.txt"))
releaseBuildType.proguardFiles.add(flutterProguardRules)
if (File("${project.projectDir}/proguard-rules.pro").exists()) {
    releaseBuildType.proguardFiles.add(proguardRulesPro)  // 文件名固定，放 android/app/ 下即生效
}
```

因此 `android/app/proguard-rules.pro` **无需在 build.gradle 中声明也会被自动接入**。当前该文件内容：

```proguard
-keep class * extends androidx.room.RoomDatabase {
    <init>();
}
```

用途：WorkManager 内部依赖 Room，Room 通过反射 `newInstance()` 实例化 `WorkDatabase_Impl`。`room-runtime` 自带的 consumer 规则只保留类名、不保留成员，R8 9.x（AGP 9.0.1）会删除无静态引用的无参构造函数，导致 `InitializationProvider` 阶段抛 `InstantiationException`——此时 Flutter 引擎尚未启动，表现为应用一直白屏。

验证规则是否生效（构建产物）：

- `build/app/outputs/mapping/release/configuration.txt` — 应包含 `proguard-rules.pro` 来源标注
- `build/app/outputs/mapping/release/seeds.txt` — 应出现 `WorkDatabase_Impl: WorkDatabase_Impl()`

### ABI 控制

**只出单一 APK**：`flutter build apk --release --target-platform android-arm64`，产物为单个 `app-release.apk`（约 11MB）。`--target-platform android-arm64` 只编译 arm64 的 AOT 产物；不要加 `--split-per-abi`，那会产出按 ABI 拆分的多个包。

插件自带的 `.so` 通过 `android/app/build.gradle` 的 `packaging { jniLibs { useLegacyPackaging = true } }` 压缩存储，体积约为不压缩时的一半；移除该配置会让 APK 涨到约 22MB。

### versionCode

单包构建下 APK 内 versionCode 始终等于 `pubspec.yaml` 的 build 号，不做 ABI 编码改写。

（历史备注：`android/gradle.properties` 里的 `force-version-code-ignoring-abi=true` 只在 `--split-per-abi` 时生效，单包构建下为惰性开关，保留无害。）

出包后务必核对：

```bash
D:/Softwaredata/Android/SDK/build-tools/<ver>/aapt2 dump badging <apk> | grep versionCode
```

### APK 体积翻倍（native 库改为 STORED）

升级到 Flutter 3.47 / AGP 9.0.1 后，arm64 release 包从 ~11MB 涨到 ~21MB，原因是 native 库打包方式变化：

| | `extractNativeLibs` | 存储方式 | libflutter.so | APK 体积 |
|---|---|---|---|---|
| 1.3.7 及之前（AGP 8.2） | `true` | DEFLATE 压缩 | 4.76 MB（raw 10.22 MB） | ~11 MB |
| 现在（AGP 9.0.1） | `false` | STORED 不压缩、页对齐 | 11.20 MB | ~21 MB |

- raw 体积只涨了约 1 MB（引擎本身变化），其余是“不再压缩”导致
- `extractNativeLibs=false` 让系统直接 mmap APK 内的 `.so`，**安装后占用磁盘反而更小**、启动更快，代价是 APK 分发体积变大
- 若需要压回分发体积，在 `android/app/build.gradle` 的 `release` 里加 `packagingOptions { jniLibs { useLegacyPackaging = true } }`（会退回压缩 + 安装时解压）

另：新依赖引入 `lib/arm64-v8a/libdartjni.so`（约 0.13 MB），属正常。

### 版本号规则

Android 版本号从 `pubspec.yaml` 自动解析：

```yaml
version: 1.4.2+17
```

- `1.4.2` 对应 `versionName`
- `17` 对应 `versionCode`

说明：

- 覆盖安装主要依赖 `versionCode`
- `versionCode` 必须持续递增
- `settings_list.dart` 关于页版本展示也要和 `pubspec.yaml` 同步

## Release 签名配置

release 构建依赖以下本地私有文件：

- `android/key.properties`
- `android/app/bear_bill_release.jks`

说明：

- 这两个文件属于本地敏感材料，不应提交到仓库
- `.gitignore` 已忽略 `android/key.properties` 与 `android/app/*.jks`
- `key.properties` 中的 `storeFile` 当前指向 `app/bear_bill_release.jks`

## 自动记账说明

当前自动记账主路径是通知监听，不是无障碍。

实现链路：

1. Android 侧 `NotificationListenerServiceImpl` 监听通知
2. 通过 `bear_bill/auto_record` MethodChannel 传给 Flutter
3. `AutoRecordService.instance.init()` 在 `main.dart` 启动时初始化
4. Flutter 侧统一走 `AutoRecordService` 解析
5. 识别后生成候选记录，跳转记账页由用户确认

当前特性：

- 优先使用本地解析，减少对网络与 API 配额的依赖
- 支持支付宝与主流银行卡通知场景
- 支付候选记录默认不直接入库，避免误识别产生脏数据
- 点击通知后也会回到统一解析链路，避免旧入口粗解析错单

注意：

- 当前主路径已经不再依赖无障碍服务
- 若文案里仍看到无障碍相关描述，应视为遗留信息，不代表当前实现

## 快速开始

### 安装依赖

```bash
flutter pub get
```

### 运行调试

```bash
flutter run
```

### 执行测试

```bash
flutter test
```

### 构建 arm64 Release APK

```bash
flutter build apk --release --target-platform android-arm64
```

输出文件：

```text
build/app/outputs/flutter-apk/app-release.apk
```

注意：产物即单一 `app-release.apk`（arm64-v8a，约 11MB）；若产物名带 ABI 后缀，说明误加了 `--split-per-abi`。

发布归档命名规则：

```text
releases/bear_bill_{x.y.z}_{YYYYMMDD}_{HHmm}.apk
```

## Windows 中文路径问题

如果 Windows 用户名包含中文，Gradle 或 Kotlin 编译可能失败。建议将 Flutter、Gradle、Pub 缓存迁移到纯英文路径，并配置以下环境变量：

- `GRADLE_USER_HOME`
- `PUB_CACHE`
- `JAVA_HOME`
- `ANDROID_HOME`

## 项目结构

```text
bear_bill/
├── docs/
│   ├── CONFIGURATION.md
│   ├── DEPENDENCIES_PATH.md
│   ├── MAINTENANCE.md
│   └── UI_REDESIGN.md
├── lib/
│   ├── main.dart
│   ├── config/
│   ├── models/
│   ├── pages/
│   ├── providers/
│   ├── services/
│   ├── theme/
│   └── utils/
├── android/
├── assets/
├── README.md
└── pubspec.yaml
```

重点服务文件：

- `lib/services/auto_record_service.dart`
- `lib/services/database_backup_service.dart`
- `lib/services/notification_service.dart`
- `lib/services/storage_service.dart`

## 常见检查命令

```bash
flutter doctor -v
flutter pub get
flutter test
flutter build apk --release --target-platform android-arm64
```
