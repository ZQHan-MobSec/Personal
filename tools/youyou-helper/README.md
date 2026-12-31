# 小悠助手

HarmonyOS 手机应用。收到带 `红包` 的通知后，在本机播放提示音。微信红包通知通常显示为 `[微信红包]`。

- 应用名称：小悠助手
- 包名：`com.example.rdnoti`
- 模型：Stage
- 兼容 / 目标版本：`6.0.2(22)`
- 页面标题：悠悠助你抢大包

## 功能

- 打开并保持完整蓝牙，用已配对设备地址订阅本机通知；配对设备不必一直在线。匹配标题或正文中的 `红包`，包括微信的 `[微信红包]`
- 前台可试听提示音
- 页面滑块调节本应用播放音量，显示为百分比，默认 `0.5%`
- 「个性化语音」打开时播放 `redpacket_alert.mp3`，关闭时播放默认叮咚提示音
- 媒体音量正常时走媒体流，音量键可调
- 媒体被静音或音量为 0 时改走闹钟流，页面音量滑块仍然有效
- 音量和语音开关保存在应用本地文件中，前台试听和后台提醒共用

## 环境

- DevEco Studio 26 或兼容版本
- HarmonyOS SDK，工程按 API 22 配置
- 已登录华为开发者账号
- 目标手机开启开发者模式和 USB 调试

## 在另一台电脑上打开

1. 解压本压缩包。
2. 用 DevEco Studio 打开解压后的工程根目录。
3. 如提示缺少依赖，在工程根目录执行 `ohpm install`。
4. 本压缩包不含本机调试证书和密钥。请在新电脑上重新自动签名，不要直接复用其他电脑的调试签名。

## 自动签名

调试包会绑定设备 UDID，只能安装到 Profile 里登记过的手机。

1. 手机连接电脑，确认设备在线。
2. 打开 **File > Project Structure > Signing Configs**。
3. 登录华为开发者账号，勾选自动生成签名。
4. 如提示受限权限，确认已包含 `ohos.permission.SUBSCRIBE_NOTIFICATION`。
5. 应用该签名后重新编译。

当前工程声明了两项权限：

- `ohos.permission.ACCESS_BLUETOOTH`
- `ohos.permission.SUBSCRIBE_NOTIFICATION`

`SUBSCRIBE_NOTIFICATION` 属于受限权限。调试 Profile 里如果没有这项 ACL，安装会失败。

## 真机调试安装

推荐直接用 DevEco Studio 的运行按钮，安装到当前连接的目标手机。

也可以命令行安装已签名 HAP：

```bash
hdc list targets
hdc install -r entry/build/default/outputs/default/entry-default-signed.hap
hdc shell aa start -a EntryAbility -b com.example.rdnoti
```

查看目标手机 UDID：

```bash
hdc shell bm get --udid
```

## 首次使用

1. 打开手机完整蓝牙并保持开启，至少配对过一台耳机、手表或音箱。配对后设备不必一直在线。
2. 打开应用，允许蓝牙权限。
3. 点击「一键开启红包语音提醒」，打开“允许获取本机通知”，并勾选微信。
4. 用「试听红包提示音」确认能出声。
5. 需要对比默认音时，关闭「个性化语音」后再试听。

## 常见问题

- 安装失败 `9568423`：当前手机 UDID 不在调试 Profile 中。在这台电脑上重新自动签名后再装。
- 安装失败 `9568289`：Profile 未授予 `SUBSCRIBE_NOTIFICATION`。重新自动签名，并确认 ACL 已带上该权限。
- 安装失败签名不一致：先卸载旧包再装。`hdc uninstall com.example.rdnoti`
- 静音后页面音量无效：确认已使用本工程最新代码。媒体静音时应改走闹钟流。
- 调试包过期：重新自动签名后再安装。实名开发者调试签名通常最长 1 年。

## 目录说明

- `AppScope/`：应用名称、图标
- `entry/src/main/ets/pages/Index.ets`：首页
- `entry/src/main/ets/common/SoundAlertHelper.ets`：提示音播放与音量
- `entry/src/main/ets/extension/WearableNotificationExt.ets`：通知匹配与后台提醒
- `entry/src/main/resources/rawfile/redpacket_alert.mp3`：个性化语音

未打包内容：本机签名材料、编译产物、IDE 缓存、音频实验环境和中间文件。这些不影响在其他电脑上打开工程并重新签名安装。
