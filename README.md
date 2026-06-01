# Lark Bridge Skill

一键搭建飞书 ↔ Claude Code 桥接机器人，支持私聊和群聊。**所有组件装到非 C 盘**。

## 安装

```powershell
# 复制整个 lark-bridge 文件夹到 ~/.claude/skills/
Copy-Item .\lark-bridge\ $env:USERPROFILE\.claude\skills\lark-bridge\ -Recurse -Force
```

## 使用

在 Claude Code 中说：
- "setup Feishu bot"
- "install lark-channel-bridge"
- "帮我把飞书接入 Claude"

Skill 会自动：
1. 检测/安装 Node.js（让你选 D/E/F 盘）
2. 装 Claude CLI + lark-channel-bridge
3. 生成二维码让你扫码创建飞书应用
4. 修复 Windows 弹窗问题
5. 注册开机自启（登录即上线）
6. 后台静默运行，无窗口

## 前提

- Windows（macOS 不需要那些 Window 补丁）
- 飞书/Lark 账号
- 扫码用的飞书 App
