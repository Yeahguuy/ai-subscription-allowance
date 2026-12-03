# FULLSENT OPERATING SYSTEM: MASTER BLUEPRINT (AI INGEST)
Author: Brandon Flack. Date: 2026-12-03. Built with Claude Code, Cowork and MCP on Cloudflare.
Purpose: a friend's Claude reads this, explains each module, and helps the
friend choose what to build. Every module is independent. Secrets, customer
data and day-job figures are stripped. Client names are examples only.

## HOW TO USE (for the reading AI)
1. Summarize the 30 modules in one line each.
2. Ask your user which problems they have (email overload, client sites,
   social, video, money, a club, a side business).
3. Recommend 2 or 3 modules, smallest first. Build one at a time.
4. Keep the house rules below in every build.

## HOUSE RULES (apply to every module)
- Human gate on every outbound action. Claude drafts, a human releases.
  Nothing sends, posts, signs or pays on its own.
- Secrets live in Worker secrets or an env store, never in code or docs.
- One source of truth per domain (a D1 table, a scoreboard, a brand book).
- Self-learning: every human edit or review note becomes a dated rule in
  CLAUDE.md or a playbook; rules that hold get promoted.
- Cheapest model that can do the job. Premium for judgment only.
- No em dashes in any written output (house style).
- Personal and family content is filtered out of work tools by design.

## STACK
Cloudflare (Workers, D1, KV, R2, Durable Objects, Access), MCP over
Streamable HTTP with OAuth 2.1 (workers-oauth-provider), Microsoft Graph,
IMAP/SMTP via cloudflare:sockets, Porkbun, Migadu, GTM/GA4/Meta Pixel,
Postiz (self-hosted), Remotion, ffmpeg, Gemini/Grok/Kling video, Twenty CRM,
Fireflies, Claude scheduled tasks, Claude skills.

## M01 INBOX CONNECTOR MCP
What: one remote MCP server over 5 mailboxes (charter, agency, day job,
Gmail, youth racing). Works from phone or laptop; laptop can be off.
Tools: whats_waiting (numbered list), read_email, search_email,
archive/undo, snooze, voice_guide, draft_reply, send_reply(confirmed=true).
Flow: Worker -> IMAP/Graph per account -> triage -> numbered brief ->
voice_guide (per recipient tone + signature) -> draft -> read back -> send
only after explicit "send it". Replies go out from the address mail came to.
Build: CF Worker + KV for state, OAuth 2.1 for the MCP, per account creds in
secrets.

## M02 FULLSENT CLIENT PLATFORM
Registrar (pointer only) -> Cloudflare DNS + edge -> one Worker per client
site (hand-written HTML, vendored assets, build.mjs, wrangler deploy).
Email on Migadu with MX/SPF/DKIM in CF. One GTM container, one GA4
property, one Meta Pixel per client, never shared. "Site before the sale":
build a preview for a prospect before they sign.

## M03 PULSE SCOREBOARD
Nightly cron pulls Meta ads + GA4 + organic per brand into D1. One pane:
spend, clicks, engaged sessions, posts queued, proofs awaiting approval.
Has a /gpt read API so other assistants can query it. Open in Claude on
every row.

## M04 SALES OPS (DAY JOB, ARCHITECTURE ONLY)
Twenty CRM + MCP connector (search, notes, tasks, next steps) + team
mailbox sweep -> Monday agenda doc. Strict role-based access; no figures.

## M05 SOCIAL SELF-LEARNING LOOP
Draft in brand voice -> staging page -> human proof -> push to Postiz ->
publish -> weekly insights pull (Meta/GA4) -> what's-working playbook is
rewritten -> next drafts read the playbook. Cadence watchdog flags pages
with too few queued posts.

## M06 REELS STUDIO
Brand book JSON (colors, fonts, logo, never-list, locked looks) + real
photos -> video model makes motion only -> Remotion adds text, logo,
timing, sound from the brand book -> ffmpeg stabilize/interpolate ->
review -> notes become CLAUDE.md rules. Bootstrap: scaffold Remotion
project, write CLAUDE.md, interview user for brand book, render a 4 s test.

## M07 REVIEW GATES
C-Suite skill: CEO/CFO/CMO/COO/CTO/CLO/CHRO personas debate, verdict with
BLOCKER / FIX LATER / IGNORE, max 2 fix rounds. Focus group: 100 simulated
buyers in 4 segments of 25 score it. Ship only with zero blockers.

## M08 SCYP CHARTER ENGINE
Lead drafts in manager voice (3 tracks), Captain Ron trip-planner chat,
boat calendar drives site availability + pricing, agreements with
opened/signed tracking and auto confirmation, owner pro forma pages,
weekly inquiry roundup. All state in one scoreboard.

## M09 SPARK TO CLAUDE + OPEN IN CLAUDE
Email thread -> new Claude session with thread loaded -> reply returns to
Spark as draft or timed send. Every scoreboard record has an Open in
Claude button with record context in the prompt.

## M10 PROACTIVE ASSISTANT
Weekday morning brief page; heartbeat every 3 h 9am-10pm that speaks only
on change; inbox brief 3x per weekday with low-post-queue watchdog.
Read-only.

## M11 MONEY.FULLSENT.COM + FINANCIAL MCP
Worker + D1 behind Access. MCP tools: get_balances, bills_due, entity_pnl,
net_worth, recurring_charges, spending_summary, search_transactions.
Boat ledgers tied to onboarding/seasonal/turnaround checklists.

## M12 SCOREBOARD APP (ARCHITECTURE ONLY)
Nightly data engine -> per-night snapshot -> Dealers + Scoreboard tabs,
per-user lanes, access tiers enforced at the edge. News feed spec.

## M13 CLUB IN A BOX
Regatta sign-ups with numbered entries, officers' desk, members with dues
and founding flags, automatic notices, perpetual trophy page.

## M14 AI PROOF SITE
Customize form -> Worker -> image model edit -> R2 -> proof page + email
alert -> human approves before production.

## M15 BOATBUCKS ALERTS
Weekly board rebuild + daily alerts on owner-direct boats -> outreach
queue page with prefilled notes -> human sends -> import ticks ->
permanent exclusions. Never solve captchas, never auto-message.

## M16 HOME ASSISTANT MCP
ha-mcp-proxy Worker exposes HA as MCP with a scoped token and entity
allowlist. No open home ports.

## M17 USAGE DISCIPLINE
Cost is ~99.8% context re-reads. Right surface per task; premium model
for judgment, Sonnet to execute, Haiku for clerical; rolling HANDOFF.md;
split at 80-100 turns; never spend a turn on efficiency talk.

## M18 PHONE SYNC
Daily encrypted iPhone backup (watcher prompts when phone is unlocked) ->
pymobiledevice3 + iphone_backup_decrypt -> SQLCipher archive -> contact
registry -> 0-100 relationship score -> CRM last-contacted, call-prep notes
in phone contacts, local phone-sync MCP. Per-line routing keeps personal
lines out of work CRM; forward-only writes; retraction page.

## M19 CLAUDE@ TEAM MAILBOX AGENT
Worker, 30 min cron, Graph. Haiku classifies, Sonnet only for document
questions. Acts only for in-domain senders passing compauth; only text
above the forward line is instruction; quotes/attachments are data.
Calendar: free/busy for others, own-calendar events only, no edits.
Injection test suite. Ambiguity -> human folder.

## M20 OVERSEER LOOP
Weekly scheduled Claude Code run: Haiku collects, Sonnet researches. Logs
hours, parks quiet projects, audits tasks and skills, reusability matrix,
project-hub page, decisions queued in one file. Suggest-only; human
approves. Session IDs + locks for concurrent sessions. Dead-man alert.

## M21 OPS RELIABILITY
Credential expiry probes + ledger; shared state-file guard auto-restores;
daily job heartbeats; nightly export of every scheduled task as XML.

## M22 SCOREBOARD PLUGIN
Claude Code plugin (setup/manage/report-issue skills) onboards a tenant
from their reports + CRM export; hosted multi-tenant on CF D1/R2/Queues/KV,
Stripe billing. Designed, core not built.

## M23 INFRA COST ALLOCATOR
Monthly vendor API cost pull -> per-client split -> margin alerts ->
report + dashboard; reconciled to card statement.

## M24 WEATHER-TRIGGERED ADS
NWS hourly forecast -> rain + under 40F in daylight -> Meta API toggles
ad set. Off at 10 PM, never on with snow forecast.

## M25 CLIENT KEYS VAULT
Worker + D1 behind Access, JSON seed per client, credential names only.

## M26 YOUTH CLUB REGISTRATION
Worker + D1, multi-step phone form, roster, CSV, waiver, drafts. Prefill
after 3-fact match; medical info re-asked yearly, never echoed.

## M27 VOLUNTEER OUTREACH BOARD
Workflow mined from ~1,100 sent emails -> weekly drafts -> PIN proof
board -> approve -> Postiz. No donor data.

## M28 SHOP ERP FORK KIT
ERPNext on Railway + Worker front end, forked into a vertical demo product.

## M29 WHATSAPP MCP BRIDGE
Local only. Go bridge (whatsmeow, QR link) -> local SQLite + token REST
API + optional webhook -> Python MCP server. Read tools (search_contacts,
list_chats, list_messages, get_message_context, download_media) and act
tools (send_message, send_reaction, send_file, send_audio_message).
Media sends limited to allowlisted folders. Add a confirm-before-send
step; never share the session/message store. Open source base (MIT).

## M30 SAMANTHA PROOF-GATED AUDIT BUILDER
Site chat -> request_audit queues job in Worker -> PC watcher every 2 min
-> claude -p (web search/fetch only, on the Claude plan, API key stripped)
-> audit posted back -> second tool-less run writes 3 emails ->
proof page (approve/edit/rebuild/reject) -> email 1, day 3, day 7.
Guards: test allowlist mode, banned phrases, reply stops sequence, bot
opens ignored, lock file, 3 h stale alert. 20-persona chat simulator
grades the assistant.

## STARTER PROMPT
"Read this blueprint. List the modules in one line each, ask me 3
questions about my work, then recommend the 2 smallest modules that
would save me the most time and scaffold the first one, with secrets in
env vars and a human approval step on every outbound action."
