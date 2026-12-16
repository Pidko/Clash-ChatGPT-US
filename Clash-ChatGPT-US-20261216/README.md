# Clash Verge 中让 ChatGPT 固定走美国节点

这个工具包会在 Clash Verge Rev 中建立一条独立的 ChatGPT 美国线路：

- 创建一个名为 `ChatGPT-US` 的 `url-test` 策略组，只包含美国节点（例如“美国 A”～“美国 I”），自动选择延迟最低的美国节点；
- 创建一个本地专用入站 `127.0.0.1:7901`，出站强制绑定 `ChatGPT-US`；
- 开启系统 PAC 自动代理：`openai.com` / `chatgpt.com` / `oaistatic.com` / `oaiusercontent.com` 等 OpenAI 域名走 `7901`，其余流量继续走原来的代理端口和你在 Clash Verge 中选择的模式/节点；
- 规则模式顶部额外加入 `ChatGPT.exe`、`codex.exe` 进程规则和 OpenAI 域名规则作为兜底。

因为专用入站的 `proxy` 设置优先于规则的 `mode`，所以切换“规则/全局/直连”或修改其他策略组节点时，ChatGPT 仍然固定走 `ChatGPT-US`。

> 本包**不包含**订阅地址、账号或节点信息，需要你在目标电脑上导入自己的订阅。

## 包含的文件

| 文件 | 用途 |
| --- | --- |
| `Script.js` | Clash Verge 全局扩展脚本，负责创建策略组、端口和规则 |
| `pac.js` | PAC 自动代理脚本，按域名分流 |
| `Install-ChatGPT-US.ps1` | 自动安装脚本（备份、复制全局脚本、修改 `verge.yaml`） |
| `Install.cmd` | 双击运行 `Install-ChatGPT-US.ps1` 的入口 |
| `README.md` | 本说明 |

## 前提条件

- Windows 10 / 11。
- 较新的 Clash Verge Rev（本包在 **Clash Verge Rev 2.6.0 + Mihomo 1.19.35** 上验证；旧版本可能不支持 `listeners[].proxy`）。
- 已在 Clash Verge 中导入并选中你自己的订阅。
- 订阅中包含名称可识别的美国节点。当前脚本匹配的名称关键词：
  `美国`、`🇺🇸`、`US`、`USA`、`US+数字`、`United States`、`美西`、`美东`、`洛杉矶`、`旧金山`、`圣何塞`、`硅谷`、`西雅图`、`纽约`、`芝加哥`、`达拉斯`、`凤凰城`、`迈阿密`、`华盛顿`。
- 本地端口 `7901` 未被其他程序占用。
- 本方案依赖**系统代理（PAC 模式）**。需要保持 Clash Verge 运行且系统代理开启。

## 自动安装步骤

1. 在目标电脑上安装并启动 Clash Verge Rev，导入自己的订阅并选中它。
2. **从托盘完全退出 Clash Verge**（不是只关闭窗口）。安装脚本会检测到 Clash Verge 正在运行并拒绝修改。
3. 解压本工具包，双击 `Install.cmd`；或打开 PowerShell 运行：

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-ChatGPT-US.ps1
   ```

   如果目标电脑上已有自定义全局脚本或自定义 PAC，脚本会停下并提示。先确认/备份，必要时再运行：

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-ChatGPT-US.ps1 -Force
   ```

4. 脚本会自动：
   - 备份现有的 `profiles\Script.js` 和 `verge.yaml`；
   - 将 `Script.js` 写入全局扩展脚本位置；
   - 在 `verge.yaml` 中设置 `enable_system_proxy: true`、`proxy_auto_config: true`，并把 `pac_file_content` 替换为 `pac.js` 的内容；
   - 不修改订阅，也不会下载任何东西。
5. 重新启动 Clash Verge，确认“系统代理”处于开启状态（应为 PAC 模式）。
6. 启动或重启 ChatGPT。之后不需要再在 Clash Verge 里单独选择 OpenAI 组；ChatGPT 会自动走 `ChatGPT-US`。

## 安装后的验证

启动 Clash Verge 和 ChatGPT 后，在 PowerShell 中运行：

```powershell
# 应该能看到 127.0.0.1:7901 正在监听
netstat -ano | findstr :7901

# 系统代理应为 PAC：ProxyEnable 为 0，AutoConfigURL 指向 /commands/pac
Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' |
  Select-Object ProxyEnable, AutoConfigURL
```

也可以在 Clash Verge 的“连接”页面确认 `chatgpt.com` 的连接经过 `ChatGPT-US`。如果 ChatGPT 已经启动，`netstat -ano | findstr :7901` 中应能看到 `ChatGPT` 进程发起的已建立连接。

## 手动安装（高级）

如果不运行安装脚本，可以手动完成：

1. 完全退出 Clash Verge。
2. 打开 Clash Verge 的全局扩展脚本（不同版本入口可能在“设置”或“订阅”页，名称为“全局扩展脚本”），把 `Script.js` 的全部内容粘贴并保存。
3. 打开配置目录（Windows 默认 `%APPDATA%\io.github.clash-verge-rev.clash-verge-rev`）下的 `verge.yaml`：
   - 设置：

     ```yaml
     enable_system_proxy: true
     proxy_auto_config: true
     ```

   - 把 `pac_file_content: |` 下面的旧内容替换为 `pac.js` 的内容；`pac.js` 的每一行前面加两个空格，保持 `pac_file_content: |` 这一行在最上面。
   - 如果 `verge.yaml` 中已经有自定义 PAC，先备份再改。
4. 重新启动 Clash Verge，确认系统代理开启（PAC 模式）。

## 常见问题

**ChatGPT 没有走美国节点？**

- 确认已重新启动 Clash Verge，并且“系统代理”开启。
- 确认 `Script.js` 在全局扩展脚本中，而不是只放在某个订阅的扩展脚本里。
- 在 Clash Verge 中查看 `ChatGPT-US` 组是否包含美国节点。没有匹配到美国节点时，脚本会退化为使用所有节点，因此不再保证美国。
- 如果订阅把美国节点改成了不含上述关键词的名字，请调整 `Script.js` 中的 `usPattern` 和 `usFilter`。

**ChatGPT 无法联网？**

- 确认 Clash Verge 正在运行、系统代理开启，且 `7901` 端口在监听。
- 确认已经选中一个有效订阅，且 `ChatGPT-US` 组内至少有一个可用美国节点。
- 如果刚刚重装/重置过 Clash Verge，请重新运行安装脚本。

**浏览器访问 ChatGPT 也走美国？**

- 这是预期行为：PAC 按域名分流，所有程序访问 OpenAI 相关域名都会走 `7901`。其他网站不受影响。非 OpenAI 的第三方统计/遥测域名仍会跟随你当前的代理模式。

**使用 TUN 模式可以吗？**

- 保持系统代理开启时，PAC 依然生效。
- 如果关闭了系统代理、只用 TUN：
  - 规则模式下有 `PROCESS-NAME,ChatGPT.exe` 和 OpenAI 域名规则兜底；
  - 全局/直连模式下无法按进程或单独端口固定 ChatGPT，因此不能保证美国线路。

**订阅更新后需要重做吗？**

不需要。规则在全局扩展脚本里，会应用到所有订阅；PAC 设置保存在 Clash Verge 应用配置中。以后重新导入订阅、切换订阅，都不需要再运行安装脚本。

**如果目标电脑重置了 Clash Verge 应用数据？**

安装脚本本身的备份位于配置目录（`verge.yaml.bak-<时间>`、`Script.js.bak-<时间>`）。如果配置目录被整体清空，备份也会一起消失；只要保留下本工具包，重新导入订阅后再运行一次 `Install.cmd` 即可。

**端口冲突怎么办？**

如果 `7901` 已被占用，需要同时修改：

- `Script.js` 中专用入站的 `port: 7901`；
- `pac.js` 中 OpenAI 域名返回的 `PROXY 127.0.0.1:7901`。

## 卸载 / 恢复

- 关闭 Clash Verge，把安装脚本生成的 `.bak-<时间>` 文件恢复回原文件名，再重新启动 Clash Verge。
- 或者只把全局扩展脚本恢复原内容，并在 `verge.yaml` 中把 `proxy_auto_config` 改回 `false`。
