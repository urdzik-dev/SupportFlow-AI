<div align="center">

# SupportFlow AI

**Omnichannel AI Customer Support System built in a single unified n8n workflow**

[![n8n](https://img.shields.io/badge/n8n-Workflow-EA4B71?style=for-the-badge&logo=n8n&logoColor=white)](https://n8n.io/)
[![OpenAI](https://img.shields.io/badge/OpenAI-GPT--4o--mini%20%2B%20Embeddings-412991?style=for-the-badge&logo=openai&logoColor=white)](https://platform.openai.com/)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-pgvector-336791?style=for-the-badge&logo=postgresql&logoColor=white)](https://github.com/pgvector/pgvector)
[![Telegram](https://img.shields.io/badge/Telegram-Bot%20API-26A5E4?style=for-the-badge&logo=telegram&logoColor=white)](https://core.telegram.org/bots/api)
[![WhatsApp](https://img.shields.io/badge/WhatsApp-Cloud%20API-25D366?style=for-the-badge&logo=whatsapp&logoColor=white)](https://developers.facebook.com/docs/whatsapp/cloud-api)
[![Google Sheets](https://img.shields.io/badge/Google%20Sheets-Ticketing-34A853?style=for-the-badge&logo=googlesheets&logoColor=white)](https://sheets.google.com/)

[Overview](#-overview) • [Workflow Breakdown](#-workflow-breakdown) • [Architecture](#-architecture) • [Quick Start](#-quick-start) • [Testing](#-testing)

<br/>

<img src="docs/overview.png" alt="SupportFlow AI — Unified n8n Workflow" width="100%" />

</div>

---

## 🎯 Overview

**SupportFlow AI** automates frontline customer support across **Telegram** and **WhatsApp** from one self-contained n8n workflow.

Instead of splitting logic across multiple fragile bots, SupportFlow AI unifies **AI chat, RAG knowledge search, ticket logging, and live operator handoff** into a single clean architecture:

- **Answers product questions** strictly from your own PDF documentation (`OpenAI Embeddings + pgvector`).
- **Remembers conversation context** per customer and per channel (`PostgreSQL Chat Memory`).
- **Logs structured tickets** automatically to **Google Sheets** for bugs, billing, and account issues.
- **Escalates seamlessly to a human operator** in a Telegram support group — and delivers the operator's reply straight back to the customer in Telegram or WhatsApp.

---

## 🧩 Workflow Breakdown

The workflow is organized into **4 modular lanes** inside a single canvas (zero Telegram webhook conflicts):

| Lane | Responsibility | Key Stack |
| :--- | :--- | :--- |
| **1. Omnichannel AI Agent** | Normalizes Telegram & WhatsApp messages, runs triage rules, calls tools, and replies in the original channel. | `OpenAI gpt-4o-mini`, `Postgres Memory` |
| **2. Operator Handoff Bridge** | Listens for human replies in the Telegram Operator Group, extracts customer `Channel` & `Chat ID`, and forwards the message. | Single shared `Telegram Trigger`, `WhatsApp Cloud API` |
| **3. RAG Query API** | Synchronous `POST /webhook/rag-query` endpoint returning grounded answers + source citations. | `text-embedding-3-small (1536d)`, `pgvector HNSW` |
| **4. RAG Ingestion API** | Automated `POST /webhook/rag/ingest` pipeline that downloads PDFs, chunks text, generates embeddings, and indexes them. | `Extract From File`, `OpenAI Embeddings`, `Postgres` |

---

## 📸 Visual Walkthrough

### Omnichannel AI Support Agent & Two-Way Operator Handoff
Unified intake from Telegram & WhatsApp → OpenAI Agent with 3 tools (`Search Knowledge Base`, `Create Support Ticket`, `Escalate To Operator`) → Two-way human reply routing:

<img src="docs/agent-and-handoff.png" alt="AI Support Agent and Operator Handoff" width="100%" />

### OpenAI + pgvector RAG Pipelines (Query & PDF Ingestion)
End-to-end document ingestion and top-5 cosine similarity retrieval with retry & fallback handling:

<img src="docs/rag-pipelines.png" alt="OpenAI RAG Query and Ingestion Pipelines" width="100%" />

---

## 🏗 Architecture

<details>
<summary><strong>Click to view full system diagram (Mermaid)</strong></summary>

```mermaid
flowchart TB
    TG([Telegram User]) --> TGT[Telegram Trigger]
    WA([WhatsApp User]) --> WAT[WhatsApp Trigger]

    TGT --> PRIV{Private Chat?}
    PRIV -->|Yes| NTG[Normalize Telegram]
    WAT --> NWA[Normalize WhatsApp]

    NTG --> UNI[Unified Message]
    NWA --> UNI
    UNI --> AG{{Support Agent · gpt-4o-mini}}

    AG -.-> MEM[(Postgres Memory)]
    AG -->|Tool 1| KB[RAG Query · /webhook/rag-query]
    AG -->|Tool 2| GS[(Google Sheets · Tickets)]
    AG -->|Tool 3| ESC[Escalate · Operator Group]

    AG --> RCH{Channel?}
    RCH -->|Telegram| RTG[Reply Telegram]
    RCH -->|WhatsApp| RWA[Reply WhatsApp]

    PRIV -->|No · Operator Group| OPR{Human Reply?}
    OPR -->|Yes| EXT[Extract Channel & Chat ID]
    EXT --> ROR{Channel?}
    ROR -->|Telegram| FTG[Forward to Telegram]
    ROR -->|WhatsApp| FWA[Forward to WhatsApp]

    KB --> OEQ[OpenAI Embeddings 1536d] --> VS[(pgvector Top-5)] --> OQA[OpenAI Grounded Answer]
```

</details>

---

## 🚀 Quick Start

### Prerequisites
- **n8n** (self-hosted or local)
- **PostgreSQL** with [`pgvector`](https://github.com/pgvector/pgvector) extension
- **OpenAI API key**
- **Telegram Bot** (`@BotFather`) & **WhatsApp Business Cloud API** credentials
- **Google Sheet** with a tab named `Tickets`

### 1. Initialize Database
```bash
psql "$DATABASE_URL" -f sql/schema.sql
```

### 2. Configure Google Sheet (`Tickets`)
Create the header row:
```text
Timestamp | Status | Priority | Channel | User | Chat ID | Title | Summary
```

### 3. Import Workflow into n8n
1. Open n8n → **Workflows** → **Import from File** → select [`workflow/SupportFlow AI — Unified Workflow.json`](workflow/SupportFlow%20AI%20%E2%80%94%20Unified%20Workflow.json).
2. Bind credentials (`OpenAI API`, `PostgreSQL`, `Telegram API`, `WhatsApp Business Cloud API`, `Google Sheets OAuth2`).
3. Replace the 3 placeholders in node settings:
   - `YOUR_GOOGLE_SHEET_ID`
   - `YOUR_OPERATOR_GROUP_CHAT_ID` *(disable Group Privacy for your bot in `@BotFather`)*
   - `YOUR_WHATSAPP_PHONE_NUMBER_ID`
4. Activate the workflow.

---

## 🧪 Testing

<details>
<summary><strong>1. Ingest a PDF into the Knowledge Base</strong></summary>

```bash
curl -X POST http://localhost:5678/webhook/rag/ingest \
  -H "Content-Type: application/json" \
  -d '{
    "file_url": "https://example.com/docs.pdf",
    "source_name": "Product Documentation",
    "source_url": "https://example.com/docs.pdf"
  }'
```

</details>

<details>
<summary><strong>2. Query the Knowledge Base directly</strong></summary>

```bash
curl -X POST http://localhost:5678/webhook/rag-query \
  -H "Content-Type: application/json" \
  -d '{"query": "How do I reset my password?"}'
```

</details>

<details>
<summary><strong>3. Test Support Flows in Telegram / WhatsApp</strong></summary>

1. **Knowledge Base:** Ask a product question → grounded answer from your ingested PDF.
2. **Ticketing:** Report a bug or billing issue → new row logged in Google Sheets (`Tickets`).
3. **Operator Handoff:** Ask for a human operator → escalation card appears in the Telegram Operator Group → reply to that card → customer receives the reply directly in Telegram or WhatsApp.

</details>

---

## 📁 Project Structure

```text
SupportFlow-AI/
├── README.md
├── docs/
│   ├── overview.png
│   ├── agent-and-handoff.png
│   └── rag-pipelines.png
├── sql/
│   └── schema.sql
└── workflow/
    └── SupportFlow AI — Unified Workflow.json
```

---

<div align="center">

Built by **[Dmytro Urdzik](https://github.com/urdzik-dev)** • Sanitized for public portfolio use (no hardcoded secrets)

</div>
