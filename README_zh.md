# Quill

Quill 是一个「对话优先」的 macOS 文档工作台。用户不需要学习菜单和功能区：想怎么改，直接告诉右侧的 LLM——「第二段再精简一点」「开头加一段摘要」「把这篇校对一下」——Agent 直接操作当前打开的文档：Word 文档按段落修改，Markdown 文档以 GitHub 风格渲染阅读、按整篇改写，纯文本、ODT、HTML、RTF 文档按块修改。每次写入前自动备份上一版。

📖 [中文版](README_zh.md) | [English](README.md)

**下载：** [最新 macOS 安装包（Apple Silicon）](https://data.kuaiyizhi.cn/quill/download) · 也可在 [Releases](https://github.com/CofficLab/Quill/releases/latest) 页面直接下载。

[![Swift](https://img.shields.io/badge/Swift-6.0+-orange.svg)](https://swift.org)
[![macOS](https://img.shields.io/badge/macOS-14.0+-blue.svg)](https://developer.apple.com/macos/)
[![License](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/CofficLab/Quill?label=release&color=blue)](https://github.com/CofficLab/Quill/releases)

## 功能

- **八个文档入口** — Word、Markdown、纯文本、ODT、HTML、RTF、PDF 与图片共用一个窗口、一个对话栏、一个 Agent。切换格式切换的是模型可用的工具，而不是使用方式。
- **对话式编辑** — 左边文档、右边对话。Word 的请求落到一小组「段落级」Agent 工具上，改动是局部的，而不是整篇重写。
- **最小改动 DOCX 引擎** — 自己解析 OPC/ZIP 与 WordprocessingML，只重新序列化 `word/document.xml`；样式、编号、图片、页眉页脚、关系文件按原压缩字节拷贝，格式因此不会被破坏。
- **有护栏的段落工具** — 读取返回带编号的大纲；写入是段落级的，自动备份（保留 15 份）、校验外部改动、原子写回。
- **Word 格式支持** — `.docx` / `.docm` 原地编辑；`.doc` 用系统 `textutil` 转换成 `.docx` 副本再编辑，界面会明确标注。
- **轻量格式同一套用法** — `.txt` / `.tex` / `.srt` / `.vtt` 按行修改；`.odt` / `.fodt` 在 `content.xml` 内重写段落与标题；`.html` 通过 DOM 修改标题、段落、列表项、表格单元格等块；`.rtf` 替换段落时控制字与字体表原样保留。每次写入前都自动备份。
- **PDF 只读** — `.pdf` 用 PDFKit 打开阅读，Agent 可按页读取文字做摘要与问答。Word 文档可在工作区标题栏或通过 `export_word_pdf` 工具导出为 PDF。
- **Markdown 阅读与改写** — `.md` / `.markdown` / `.mdown` / `.mkd` / `.mdx` 以 GitHub 风格渲染（表格、任务列表、Mermaid、tree-sitter 高亮）；Agent 以行号读取，经用户显式确认后整篇写回。
- **对话式修图** — 打开照片（PNG、JPEG、HEIC、TIFF、GIF、BMP、WebP），直接对右侧助手说「调亮一点」「暖一点」「转黑白」「去掉背景」。编辑是非破坏性的 Core Image 栈，支持撤销与还原；导出时压平为 PNG 写入插件数据目录。
- **与供应商无关的对话** — 右侧对话复用 Lumi 的 Provider 体系（OpenAI、Anthropic、DeepSeek、智谱、MiniMax、OpenRouter 等）。
- **多标签与最近打开** — 每种格式可同时打开多篇文档，最近列表持久保存。
- **中英双语界面** — 简体、繁体与英文。

## 架构

Quill 是 Lumi 家族宿主：内核、Provider 契约与插件引擎都是共享 Swift 包，App 本身只保留品牌装配。

```mermaid
graph TB
    APP[QuillApp<br/>App entry]
    HM[QuillHostManifest<br/>Brand + plugin catalog]
    FL[LumiFactory<br/>Kernel assembler]
    K[KernelCore<br/>Provider registry + plugin lifecycle]
    PF[Provider* packages<br/>Shared capability contracts]
    DK[DocxKit<br/>DOCX engine]
    PLW[PluginDocxEditor<br/>Word editing feature]
    PLM[PluginMarkdownReader<br/>Markdown reading feature]
    PLI[PluginImageStudio<br/>Image viewing + editing feature]
    PLF[PluginDocumentFormats<br/>Text / ODT / HTML / RTF / PDF feature]
    OK[OdtKit<br/>ODT + flat ODF engine]

    APP --> FL
    HM --> FL
    FL --> K
    FL --> PF
    FL --> PLW
    FL --> PLM
    FL --> PLI
    FL --> PLF
    PLF --> OK
    PLW --> DK
    K --> PF
    K --> PLW
    K --> PLM
    K --> PLI
    K --> PLF
```

- **QuillApp** 承载主窗口与设置窗口；`QuillHostManifest` 声明品牌身份、存储/主题目录与插件目录。
- **LumiFactory** 解释清单：注册基线 Provider、启动插件、装配共享 Workbench 壳（Rail、内容区、对话栏）。
- **DocxKit** 是零依赖的 OPC 归档与 WordprocessingML 段落引擎，负责校验、解析、序列化与裸负载 ZIP 写入。
- **PluginDocxEditor** 贡献 Word 入口、侧栏、工作区视图、编辑规则与四个段落级工具：

  | 工具 | 风险 | 用途 |
  | --- | --- | --- |
  | `read_word_document` | safe | 返回大纲与带编号的段落（编号即后续改写的 `index`） |
  | `replace_paragraph_text` | medium | 替换单段文字，保留原有样式与格式 |
  | `insert_paragraph_after` | medium | 在指定编号后插入段落（`0` 表示正文开头），可选样式 id |
  | `delete_paragraph` | medium | 删除单段；最后一段与表格单元格末段受保护 |
  | `export_word_pdf` | medium | 通过系统保存面板把当前文档另存为 PDF（macOS 近似排版） |

- **PluginDocumentFormats** 贡献纯文本、ODT、HTML、RTF 四个入口及其侧栏、预览，以及 PDF 阅读入口；每个可写格式提供两个工具：

  | 工具 | 风险 | 用途 |
  | --- | --- | --- |
  | `read_text_document` / `read_odt_document` / `read_html_document` / `read_rtf_document` | safe | 以带行号的行或带编号的块读取当前文档 |
  | `replace_text_document` | high | 经用户显式确认后整篇替换文本文件，并备份上一版 |
  | `replace_odt_paragraph` / `replace_html_block` / `replace_rtf_paragraph` | medium | 重写一个段落或块，保留周边结构与格式 |
  | `read_pdf_document` | safe | 读取 PDF 页面文字用于摘要与问答（PDF 只读） |

- **PluginMarkdownReader** 贡献 Markdown 入口、侧栏、渲染工作区与两个整篇级工具：

  | 工具 | 风险 | 用途 |
  | --- | --- | --- |
  | `read_markdown_document` | safe | 返回带行号的全文，便于精确定位 |
  | `replace_markdown_document` | high | 用户显式确认后整篇写回，并备份上一版 |

- **PluginImageStudio** 贡献图片入口、最近文件侧栏、画布工作区与六个 Agent 工具：

  | 工具 | 风险 | 用途 |
  | --- | --- | --- |
  | `get_image_state` | safe | 返回文件名、尺寸、编辑栈与平均颜色 |
  | `edit_image` | low | 按顺序应用 Core Image 调整（亮度、对比度、饱和度、自然饱和度、曝光、色温、旋转、方形裁剪、黑白、复古、反色） |
  | `remove_background` | low | 用 Vision 识别主体并去除背景 |
  | `undo_edit` / `reset_image` | low | 撤销一步，或还原原图 |
  | `export_image` | low | 压平编辑栈并把 PNG 写入插件数据目录 |

### 编辑流程

```mermaid
sequenceDiagram
    participant U as 用户
    participant C as 对话栏
    participant A as Agent loop
    participant T as 文档工具
    participant D as 磁盘上的文档

    U->>C: 「第三段再精简一点」
    C->>A: 发送消息
    A->>T: read_word_document
    T->>D: 读取 document.xml
    T-->>A: 大纲 + 带编号段落
    A->>T: replace_paragraph_text(index: 3)
    T->>D: 备份、改动、原子写回
    T-->>A: 结果
    A-->>C: 修改摘要
```

## 环境要求

- macOS 14.0 及以上
- Xcode 26 及以上
- Swift 6.0 及以上

## 构建与运行

```bash
git clone https://github.com/CofficLab/Quill.git
cd Quill
open Quill.xcodeproj
```

选择 **Quill** scheme，⌘B / ⌘R 构建运行。首次启动在设置里配置 LLM 供应商与 API Key。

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

包测试：

```bash
swift test --package-path Packages/DocxKit
swift test --package-path Packages/PluginDocxEditor
swift test --package-path Packages/OdtKit
swift test --package-path Packages/PluginDocumentFormats
```

## 边界

对 Word 文档，Quill 只改文字不改版式。段落样式、编号、字体、图片、页眉页脚都因为引擎不触碰对应部件而原样保留，但 Agent 无法新建表格、插入图片或调整页面布局。对 Markdown，编辑是整篇重写：格式之所以能保留，是因为模型改写的是用户看得见的正文，而且每次写入都会备份上一版。ODT、HTML、RTF 同样是「最小改动」引擎：被替换的段落或块保留段落级样式，但会丢失行内强调；ODT 只改写 `content.xml` 后重新打包 ZIP。PDF 设计上只读。版式需求请用 Word、Pages 或 LibreOffice 完成。

## 参与贡献

欢迎在 [CofficLab/Quill](https://github.com/CofficLab/Quill) 提交 Issue 和 Pull Request。

## 许可证

本项目采用 GNU General Public License v3.0，详见 [LICENSE](LICENSE)。
