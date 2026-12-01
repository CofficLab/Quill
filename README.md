# Quill

Quill is a conversation-first Word document editor for macOS. Instead of hunting through menus and ribbons, you tell the LLM what to change — "tighten the second paragraph", "add a summary at the top", "make the tone more formal" — and the agent edits the open `.docx` paragraph by paragraph, backing up the previous version before every write.

📖 English | [中文版](README_zh.md)

[![Swift](https://img.shields.io/badge/Swift-6.0+-orange.svg)](https://swift.org)
[![macOS](https://img.shields.io/badge/macOS-14.0+-blue.svg)](https://developer.apple.com/macos/)
[![License](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/CofficLab/Quill?label=release&color=blue)](https://github.com/CofficLab/Quill/releases)

## Features

- **Conversational editing** — the document sits on the left, the chat on the right. Every request is executed through a small set of paragraph-level agent tools, so changes stay localized instead of rewriting the whole file.
- **Minimal-touch DOCX engine** — Quill reads OPC/ZIP and WordprocessingML itself. Only `word/document.xml` is re-serialized; styles, numbering, images, headers, and relationships are copied byte-for-byte, so formatting survives editing.
- **Paragraph tools with guardrails** — reads return a numbered outline; edits are scoped, backed up (15 versions kept), checked against external modifications, and written atomically.
- **Word format support** — `.docx` and `.docm` are edited in place. `.doc` is converted to a `.docx` copy with the system `textutil` and clearly marked in the UI.
- **Provider-agnostic chat** — the sidebar uses the shared Lumi provider stack (OpenAI, Anthropic, DeepSeek, Zhipu, MiniMax, OpenRouter, and more).
- **Tabs and recents** — multiple documents open at once, with a persistent recent-files list.
- **Bilingual UI** — English and Simplified/Traditional Chinese.

## Architecture

Quill is a Lumi-family host: the kernel, provider contracts, and plugin engine are shared Swift packages, while the app itself only keeps brand assembly.

```mermaid
graph TB
    APP[QuillApp<br/>App entry]
    HM[QuillHostManifest<br/>Brand + plugin catalog]
    FL[LumiFactory<br/>Kernel assembler]
    K[KernelCore<br/>Provider registry + plugin lifecycle]
    PF[Provider* packages<br/>Shared capability contracts]
    DK[DocxKit<br/>DOCX engine]
    PL[PluginDocxEditor<br/>Document editing feature]

    APP --> FL
    HM --> FL
    FL --> K
    FL --> PF
    FL --> PL
    PL --> DK
    K --> PF
    K --> PL
```

- **QuillApp** hosts the main window and settings window; `QuillHostManifest` declares the brand identity, storage theme directories, and the plugin catalog.
- **LumiFactory** interprets the manifest: baseline providers are registered, plugins boot, and the shared workbench shell (rail, content area, chat pane) is wired.
- **DocxKit** is a zero-dependency engine for OPC archives and WordprocessingML paragraphs. It owns validation, parsing, serialization, and the raw-payload ZIP writer.
- **PluginDocxEditor** contributes the activity-bar entry, rail sidebar, workspace view, editing rules, and four agent tools:

  | Tool | Risk | Purpose |
  | --- | --- | --- |
  | `read_document` | safe | Return the outline and numbered paragraphs (`index` for later edits) |
  | `replace_paragraph_text` | medium | Replace one paragraph's text, keeping its style and formatting |
  | `insert_paragraph_after` | medium | Insert a paragraph after an index (`0` = document start), optional style id |
  | `delete_paragraph` | medium | Delete one paragraph; the last paragraph and cell-ending paragraphs are protected |

### Editing flow

```mermaid
sequenceDiagram
    participant U as User
    participant C as Chat pane
    participant A as Agent loop
    participant T as Docx tools
    participant D as Document on disk

    U->>C: "Tighten paragraph 3"
    C->>A: Send message
    A->>T: read_document
    T->>D: Load document.xml
    T-->>A: Outline + numbered paragraphs
    A->>T: replace_paragraph_text(index: 3)
    T->>D: Backup, apply edit, atomic write
    T-->>A: Result
    A-->>C: Summary of the change
```

## Requirements

- macOS 14.0 or later
- Xcode 26 or later
- Swift 6.0 or later

## Build and run

```bash
git clone https://github.com/CofficLab/Quill.git
cd Quill
open Quill.xcodeproj
```

Select the **Quill** scheme and build with ⌘B / ⌘R. Configure an LLM provider and API key in Settings on first launch.

Command-line build (single architecture is required by the shared kernel tooling):

```bash
xcodebuild \
  -project Quill.xcodeproj \
  -scheme Quill \
  -configuration Debug \
  -destination 'platform=macOS,arch=arm64' \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=YES \
  build
```

Package tests:

```bash
swift test --package-path Packages/DocxKit
swift test --package-path Packages/PluginDocxEditor
```

## Scope and boundaries

Quill deliberately edits text, not layout. Paragraph styles, numbering, fonts, images, headers, and footers are preserved because the engine never touches their parts, but the agent cannot create tables, insert images, or change page layout. Use Word or Pages for those tasks.

## Contributing

Issues and pull requests are welcome at [CofficLab/Quill](https://github.com/CofficLab/Quill).

## License

This project is licensed under the GNU General Public License v3.0. See [LICENSE](LICENSE) for details.
