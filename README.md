# 流放之路 2 · 台服译文简体显示与明朝体

**适配 Windows Steam 国际版《流放之路 2》（Path of Exile 2，App ID `2694490`），已核对构建号 `27337254`。** 台服译文指游戏界面的文本来源。安装后仍使用同一个 Steam 客户端和服务器。

![尸术矢技能面板，台服译文以简体字和明朝体显示](cover.png)

## 需要准备的文件

| 文件 | 用途 |
| --- | --- |
| `Bundles2/_.index.bin` | 与同批补丁资源配套的 Steam 索引 |
| `Bundles2/Tiny.V0.1.bundle.bin` | 游戏文本和界面资源，使用台服译文的繁转简版本 |
| `SHSS-MinchoD.ttf` | 截图中 Windows 当前用户加载的明朝体，字体家族名为 `SHSS` |

从原作者发布渠道取得符合当前构建的补丁，然后解压到独立目录。选择国际服、Steam、繁体转简体对应的文件。脚本只接受本项目已核对的两份文件，完整 SHA-256 见 [checksums.json](checksums.json)。补丁发布页可能已经换成新构建，若校验不符，请保留当前安装并寻找该构建的匹配文件。

- [A 大的国际服汉化与功能补丁原帖](https://www.caimogu.cc/post/2538180.html) · [版本索引与自定义字体教程](https://www.caimogu.cc/post/1632573.html)
- [方正 FW 筑紫 A 老明朝系列](https://www.foundertype.com/index.php/FontInfo/ductdetail/id/4781)

截图使用的是基于方正 FW 筑紫 A 老明朝简 D 的 `SHSS-MinchoD.ttf`。已有该定制字体时，使用校验表比对后安装。字体原版与定制版的内部家族名不同，单独改文件名无法让游戏的 `SHSS` 字体配置生效。字体和补丁资源由使用者从有权使用的来源自行准备。截图用于展示实际显示效果。

## 把下面这段发给 Agent

```text
请从 https://github.com/Hawkawk/poe2-steam-zh-mincho 获取 README、checksums.json 和 patch.ps1，
帮我给 Windows Steam 国际版《流放之路 2》配置台服译文、简体显示和明朝体。
适配 App ID 2694490、Steam 构建号 27337254。

1. 在 Steam 库里定位这款游戏的本地目录，读取 appmanifest_2694490.acf 核对构建号。
   如果游戏还开着，请让我保存退出。保留 Steam 和其他程序的运行状态。
2. 找到我已下载并解压的补丁目录和本地授权字体 SHSS-MinchoD.ttf。
   缺文件时把 README 的原作者入口给我，并告诉我具体缺哪个文件。需要登录或使用我的网盘账号时让我操作。
3. 先运行 patch.ps1 Verify 并传入 GameDir、PatchDir。检测到构建、哈希、客户端或已有文件不匹配时停在检查阶段。
   检查通过后执行 Install。脚本会备份原文件，并把游戏界面语言设为 zh-TW。
4. 用 checksums.json 核对定制字体的 SHA-256，确认字体家族名为 SHSS。
   如 Windows 已有不同版本的 SHSS，请先告诉我冲突。否则用字体预览为当前用户安装本地字体。
5. 再运行 Verify，给出核对结果、备份路径和 Restore 命令。通过 Steam 启动游戏，
   打开技能面板核对简体技能说明和明朝体。需要我操作时，告诉我停在哪一步。
```

## 手动安装

1. 通过 Steam 库打开《流放之路 2》的「管理 → 浏览本地文件」，复制游戏目录。退出游戏。首次安装游戏时先正常启动一次，让游戏生成设置文件。
2. 下载本仓库并解压。在仓库根目录打开 PowerShell，把下面两个路径替换成实际目录。补丁目录可以是一层含 `Bundles2` 的目录，也可以是直接放着两个文件的目录。

   ```powershell
   $game = 'D:\SteamLibrary\steamapps\common\Path of Exile 2'
   $patch = 'D:\Downloads\PoE2-Patch'
   .\patch.ps1 Verify -GameDir $game -PatchDir $patch
   .\patch.ps1 Install -GameDir $game -PatchDir $patch
   ```

3. 用 Windows 字体预览打开本地 `SHSS-MinchoD.ttf`，确认字体家族为 `SHSS`，按「安装」为当前用户安装。若已有其他 `SHSS` 版本，先留存原字体。脚本负责游戏文件和语言设置，字体由 Windows 管理。
4. 用 Steam 启动游戏。技能面板里的「尸术矢」和技能描述可以用来观察简体字形与明朝笔画。游戏语言保留 `zh-TW`，它控制译文选择。简体显示来自补丁。

## 恢复与更新

退出游戏，在同一 PowerShell 窗口运行下面的命令。脚本把两个游戏文件恢复到原始哈希，并还原原语言选项。字体可在 Windows「设置 → 个性化 → 字体」中单独管理。

```powershell
.\patch.ps1 Restore -GameDir $game
```

备份目录在 `Bundles2/.zh-mincho-backup-27337254`。Steam 更新构建后，该备份只适用于旧构建。若更新后需要恢复官方文件，在 Steam 的「属性 → 已安装文件 → 验证游戏文件的完整性」修复，再根据新构建重新核对补丁。
