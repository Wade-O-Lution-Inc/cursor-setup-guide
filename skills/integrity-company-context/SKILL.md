---
name: integrity-company-context
description: >-
  Retrieve grounded company/customer context via IntegrityKB Company MCP
  (get_company_context_pack, ask_company_context, find_companies, leaf tools).
  Use for customer UI, account pages, meeting history, contacts, sales/PM
  briefings, or named customers (e.g. Aligned). Do not invent company facts.
---

# Company MCP (IntegrityKB)

Read-only company knowledge via the **IntegrityKB-Company** MCP (`Integrity-kb-company`). Auth and URL live in Cursor Team MCP (use the public `*.railway.app/mcp-company` endpoint for Cloud Agents, never Tailscale-only hosts).

**Rule:** Resolve -> retrieve cited evidence -> synthesize. Never invent company facts.

## Default workflow

1. **Name unclear?** -> `find_companies` / `resolve_entity` (stop and list candidates if `ambiguous`).
2. **Default retrieve** -> `get_company_context_pack`.
3. **Deepen one area** -> leaf tools (`search_company_meetings`, timeline, docs, graph, who-knows).
4. **Prose Q&A** -> `ask_company_context` (only when prose synthesis is needed).

## Hard rules

1. **Company MCP only** for customer/company context; do not use ops `/mcp`.
2. **Read-only:** no writes to Linear, Notion, KB, or databases from this surface.
3. **Fail closed:** if MCP is disconnected/401 or returns `ok: false` / `status: not_found` / `ambiguous` / `ungrounded`, report it to the user and stop.
4. **Citations required:** every claim in UI copy, types, or briefings must map to `citations[]` or pack `sections`. Keep citation IDs in comments above UI data bindings.
5. **Warnings are gaps:** render available sections and call out `warnings[]` or empty sections explicitly instead of fabricating data.
