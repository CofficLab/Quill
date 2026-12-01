# Quill

Quill 是一个「对话优先」的 macOS Word 文档编辑器。用户不需要学习菜单和功能区：想怎么改，直接告诉右侧的 LLM——「第二段再精简一点」「开头加一段摘要」「语气改正式」——Agent 按段落完成修改，每次写入前自动备份上一版。

📖 [中文版](README_zh.md) | [English](README.md)

[![Swift](https://img.shields.io/badge/Swift-6.0+-orange.svg)](https://swift.org)
[![macOS](https://img.shields.io/badge/macOS-14.0+-blue.svg)](https://developer.apple.com/macos/)
[![License](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/CofficLab/Quill?label=release&color=blue)](https://github.com/CofficLab/Quill/releases)

## 功能

- **对话式编辑** — 左边文档、右边对话。所有请求都落到一小组「段落级」Agent 工具上，改动是局部的，而不是整篇重写。
- **最小改动 DOCX 引擎** — 自己解析 OPC/ZIP 与 WordprocessingML，只重新序列化 `word/document.xml`；样式、编号、图片、页眉页脚、关系文件按原压缩字节拷贝，格式因此不会被破坏。
- **有护栏的段落工具** — 读取返回带编号的大纲；写入是段落级的，自动备份（保留 15 份）、校验外部改动、原子写回。
- **Word 格式支持** — `.docx` / `.docm` 原地编辑；`.doc` 用系统 `textutil` 转换成 `.docx` 副本再编辑，界面会明确标注。
- **与供应商无关的对话** — 右侧对话复用 Lumi 的 Provider 体系（OpenAI、Anthropic、DeepSeek、智谱、MiniMax、OpenRouter 等）。
- **多标签与最近打开** — 同时编辑多篇文档，最近列表持久保存。
- **中英双语界面** — 简体、繁体与英文。

## 架构

Quill 属于 Lumi 系宿主：内核、Provider 契约与插件引擎都是共享 Swift Package，App 自身只保留品牌装配。

```mermaid
graph TB
    APP[QuillApp<br/>应用入口]
    HM[QuillHostManifest<br/>品牌 + 插件清单]
    FL[LumiFactory<br/>内核装配器]
    K[KernelCore<br/>Provider 注册 + 插件生命周期]
    PF[Provider* 包<br/>共享能力契约]
    DK[DocxKit<br/>DOCX 引擎]
    PL[PluginDocxEditor<br/>文档编辑功能]

    APP --> FL
    HM --> FL
    FL --> K
    FL --> PF
    FL --> PL
    PL --> DK
    K --> PF
    K --> PL
```

- **QuillApp** 承载主窗口与设置窗口；`QuillHostManifest` 声明品牌身份、存储与主题目录、插件清单。
- **LumiFactory** 解释清单：注册基线 Provider、启动插件、接好共享工作台骨架（Rail、内容区、对话尾栏）。
- **DocxKit** 是零依赖的 OPC/WordprocessingML 引擎，负责校验、解析、序列化与保留原始字节的 ZIP 写入器。
- **PluginDocxEditor** 提供入口、侧栏、工作区视图、编辑规则与四个 Agent 工具：

  | 工具 | 风险 | 作用 |
  | --- | --- | --- |
  | `read_document` | safe | 返回大纲与带编号的段落（编号即后续改写的 `index`） |
  | `replace_paragraph_text` | medium | 替换单段文字，段落样式与格式保持不变 |
  | `insert_paragraph_after` | medium | 在指定段落之后插入（`0` 表示文档开头），可指定样式 ID |
  | `delete_paragraph` | medium | 删除单段；最后一段与单元格末段受保护 |

### 编辑流程

```mermaid
sequenceDiagram
    participant U as 用户
    participant C as 对话尾栏
    participant A as Agent 循环
    participant T as 文档工具
    participant D as 磁盘文档

    U->>C: "第三段再精简一点"
    C->>A: 发送消息
    A->>T: read_document
    T->>D: 读取 document.xml
    T-->>A: 大纲 + 带编号段落
    A->>T: replace_paragraph_text(index: 3)
    T->>D: 备份、改写、原子写回
    T-->>A: 结果
    A-->>C: 改动说明
```

## 环境要求

- macOS 14.0 或更高
- Xcode 26 或更高
- Swift 6.0 或更高

## 构建与运行

```bash
git clone https://github.com/CofficLab/Quill.git
cd Quill
open Quill.xcodeproj
```

选择 **Quill** scheme，⌘B / ⌘R 运行。首次启动在设置里配置 LLM 供应商与 API Key。

命令行构建（共享内核工具链要求单架构）：

```bash
xcodebuild \
  -project Quill.xcodeproj \
  -scheme Quill \
  -configuration Debug \
  -destination 'platform=macOS,arch=arm64' \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=YES \
  build
```

包级测试：

```bash
swift test --package-path Packages/DocxKit
swift test --package-path Packages/PluginDocxEditor
```

## 边界

Quill 有意只改文字、不碰版式。段落样式、编号、字体、图片、页眉页脚因引擎不触碰对应部件而原样保留；但 Agent 不能新建表格、插入图片或调整分页。这类需求请用 Word / Pages 完成。

## 贡献

欢迎在 [CofficLab/Quill](https://github.com/CofficLab/Quill) 提交 issue 与 PR。

## 许可证

本项目采用 GNU General Public License v3.0，详见 [LICENSE](LICENSE)。
