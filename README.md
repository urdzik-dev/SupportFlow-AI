# SupportFlow AI

> Omnichannel AI Customer Support & RAG Automation built with **n8n**, **OpenAI**, **PostgreSQL + pgvector**, **Telegram**, **WhatsApp Business Cloud API**, and **Google Sheets**.

**SupportFlow AI** is a production-ready, all-in-one **n8n** workflow that automates customer support across **Telegram** and **WhatsApp Business Cloud API** using **OpenAI (`gpt-4o-mini` + `text-embedding-3-small`)**, **PostgreSQL + pgvector RAG**, **Google Sheets ticketing**, and a **two-way human operator handoff bridge** — all organized cleanly into a single importable workflow with zero webhook conflicts.

![SupportFlow AI — Unified n8n Workflow Overview](docs/overview.png)

---

## Workflow Screenshots

### 1. Omnichannel AI Support Agent & Two-Way Operator Handoff
Handles Telegram & WhatsApp intake, OpenAI `gpt-4o-mini` agent with PostgreSQL memory, RAG tool, Google Sheets ticketing, and two-way operator replies via a single Telegram trigger:

![Omnichannel AI Support Agent and Operator Handoff Bridge](docs/agent-and-handoff.png)

### 2. OpenAI + pgvector RAG Pipelines (Query & Ingestion)
Synchronous vector search (`POST /webhook/rag-query`) and PDF ingestion (`POST /webhook/rag/ingest`) powered by OpenAI `text-embedding-3-small` (1536d) and PostgreSQL `pgvector`:

![OpenAI RAG Query and Document Ingestion Pipelines](docs/rag-pipelines.png)

---

## Architecture

```mermaid
flowchart TB
    subgraph Channels["Inbound Channels"]
        TG([Telegram User])
        WA([WhatsApp User])
    end

    subgraph Lane1["1. Omnichannel AI Support Agent"]
        TGT[Telegram Trigger] --> PRIV{Private Chat?}
        PRIV -->|Yes| NTG[Normalize Telegram]
        WAT[WhatsApp Trigger] --> NWA[Normalize WhatsApp]
        NTG --> UNI[Unified Message]
        NWA --> UNI
        UNI --> AG{{Support Agent<br/>n8n AI Agent}}
        AG -.-> LLM[OpenAI gpt-4o-mini<br/>temp 0.2]
        AG -.-> MEM[(Postgres Memory<br/>per channel + user)]
        AG -->|Tool 1| KB[Search Knowledge Base<br/>HTTP → /webhook/rag-query]
        AG -->|Tool 2| GS[(Google Sheets<br/>Tickets Log)]
        AG -->|Tool 3| ESC[Escalate To Operator<br/>Telegram Group]
        AG --> RCH{Channel?}
        RCH -->|Telegram| RTG[Reply To Telegram]
        RCH -->|WhatsApp| RWA[Reply To WhatsApp]
    end

    subgraph Lane2["2. Two-Way Operator Handoff Bridge"]
        PRIV -->|No · Group| OPR{Human Reply<br/>in Operator Group?}
        OPR -->|Yes| EXT[Extract Channel & Chat ID]
        EXT --> ROR{Channel?}
        ROR -->|Telegram| FTG[Forward to Telegram]
        ROR -->|WhatsApp| FWA[Forward to WhatsApp]
    end

    subgraph Lane3["3. RAG Query API (POST /webhook/rag-query)"]
        QW[Webhook] --> OEQ[OpenAI Embeddings<br/>text-embedding-3-small]
        OEQ --> VS[(pgvector Top-5<br/>Cosine Search)]
        VS --> OQA[OpenAI gpt-4o-mini<br/>Grounded Answer]
        OQA --> QRES[Respond JSON]
    end

    subgraph Lane4["4. RAG Ingestion API (POST /webhook/rag/ingest)"]
        IW[Webhook] --> DL[Download PDF]
        DL --> PDF[Extract Text & Chunk]
        PDF --> OEC[OpenAI Embeddings<br/>1536d]
        OEC --> INS[(Insert into pgvector)]
        INS --> IRES[Respond JSON]
    end

    TG --> TGT
    WA --> WAT
    RTG --> TG
    RWA --> WA
    FTG --> TG
    FWA --> WA
    KB -.-> QW
```

---

## Key Features

- **Single unified workflow (4 swimlanes):** No duplicate Telegram webhooks — one `Telegram Trigger` cleanly routes private customer DMs to the AI Agent and operator group replies to the Handoff Bridge.
- **Omnichannel normalization:** Both Telegram and WhatsApp Business Cloud API messages are normalized into one schema (`channel`, `sessionId`, `chatId`, `messageId`, `userName`, `text`) with isolated per-user conversation memory in PostgreSQL.
- **Grounded RAG pipeline:** Built-in PDF ingestion (`POST /webhook/rag/ingest`) and synchronous vector search (`POST /webhook/rag-query`) powered by OpenAI `text-embedding-3-small` (1536d) + `pgvector` HNSW index.
- **Automated ticketing:** Logs bugs, billing, and account issues directly to **Google Sheets** with AI-assigned title, priority, and summary.
- **Two-way human operator handoff:** When a customer asks for a human or reports an urgent outage, the agent posts a structured escalation card to a **Telegram Operator Group**. Any operator simply hits **Reply** on that message, and the bridge delivers their response directly back to the customer in Telegram or WhatsApp.

---

## Tech Stack

| Layer | Technology |
| --- | --- |
| Orchestration | n8n (self-hosted / local) |
| LLM | OpenAI `gpt-4o-mini` |
| Embeddings | OpenAI `text-embedding-3-small` (`1536d`) |
| Vector Store & Memory | PostgreSQL + `pgvector` (HNSW) |
| Messaging Channels | Telegram Bot API + WhatsApp Business Cloud API |
| Ticketing | Google Sheets |
| Operator Handoff | Telegram Operator Group (two-way Reply bridge) |

---

## Repository Structure

```text
supportflow-ai/
├── README.md
├── .gitignore
├── docs/
│   ├── overview.png                                # Full 4-lane workflow overview
│   ├── agent-and-handoff.png                       # AI Support Agent + Operator Handoff Bridge
│   └── rag-pipelines.png                           # OpenAI RAG Query + PDF Ingestion
├── sql/
│   └── schema.sql                                  # PostgreSQL + pgvector table & HNSW index
└── workflow/
    └── SupportFlow AI — Unified Workflow.json      # All-in-one importable n8n workflow
```

---

## Setup Guide

### 1. Initialize PostgreSQL + pgvector
Run [`sql/schema.sql`](sql/schema.sql) against your PostgreSQL database:
```bash
psql "$DATABASE_URL" -f sql/schema.sql
```

### 2. Prepare Google Sheet (`Tickets`)
Create a Google Spreadsheet with a sheet named **`Tickets`** and the following header row:
```text
Timestamp | Status | Priority | Channel | User | Chat ID | Title | Summary
```

### 3. Create Operator Telegram Group
1. Create a Telegram group for support operators and add your bot.
2. Disable Group Privacy for the bot in `@BotFather` (`/mybots` → Bot Settings → Group Privacy → Turn off) so the bot can read operator replies.
3. Get the group Chat ID (starts with `-100...`).

### 4. Import Workflow into n8n
1. Open n8n → **Workflows** → **Import from File** → select `workflow/SupportFlow AI — Unified Workflow.json`.
2. Connect your credentials:
   - `OpenAI API`
   - `PostgreSQL`
   - `Telegram API`
   - `WhatsApp Business Cloud API`
   - `Google Sheets OAuth2`
3. Replace placeholders in node parameters:
   - `YOUR_GOOGLE_SHEET_ID` → Google Spreadsheet ID
   - `YOUR_OPERATOR_GROUP_CHAT_ID` → Operator Telegram Group ID (`-100...`)
   - `YOUR_WHATSAPP_PHONE_NUMBER_ID` → Meta WhatsApp Phone Number ID
   - `http://localhost:5678/webhook/rag-query` → your public n8n host URL if deployed remotely
4. Activate the workflow.

---

## Testing

### Ingest a PDF into the Knowledge Base
```bash
curl -X POST http://localhost:5678/webhook/rag/ingest \
  -H "Content-Type: application/json" \
  -d '{
    "file_url": "https://example.com/docs.pdf",
    "source_name": "Product Documentation",
    "source_url": "https://example.com/docs.pdf"
  }'
```

### Query the Knowledge Base directly
```bash
curl -X POST http://localhost:5678/webhook/rag-query \
  -H "Content-Type: application/json" \
  -d '{"query": "How do I reset my password?"}'
```

### End-to-End Support & Operator Handoff
1. Send a product question in Telegram or WhatsApp → AI searches the knowledge base and replies grounded in your PDF.
2. Report a bug/billing issue → AI logs a new row in Google Sheets (`Tickets`).
3. Ask for a human operator → AI posts an escalation card to the Operator Telegram Group. Reply to that card in the group → the customer receives the operator's message in Telegram or WhatsApp.

---

## Security Note
All credentials, tokens, sheet IDs, phone number IDs, and chat IDs have been sanitized with `YOUR_*` placeholders so this repository is safe to publish publicly on GitHub.
