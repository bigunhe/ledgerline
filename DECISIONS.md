# Design Decisions

A running log of the important choices in Split Buddy: what was decided, why, and what it cost.
Newest entries go at the bottom. Entries are never rewritten; if a decision changes, a new entry replaces it.

---

## 001: Build a group expense splitter on a double-entry ledger
**Date:** 2026-12-18
**Decision:** The project started as "Ledgerline", a generic money ledger. It is now **Split Buddy**, an app for friends to track shared expenses on trips and hangouts: who paid, who consumed what (equally, by shares, or item by item), and who owes whom.
**Why:** A generic ledger is a practice exercise with no users. Splitting group expenses is a real problem (manual notes and AI chats get the math wrong, especially when people consume different amounts). The ledger ideas still apply: every expense is a set of entries that sum to zero.
**Trade-off:** More product scope (groups, members, joining, settle-ups), so Phase 1 takes roughly 10–12 days instead of 7.

## 002: Spring Boot 4.x on Java 21
**Date:** 2026-12-17
**What it is:** *Spring* is a Java framework that creates your objects and connects them to each other (dependency injection), and provides ready-made building blocks for web APIs, databases and transactions. *Spring Boot* is Spring with sensible defaults: it configures those building blocks automatically from the libraries you add, and includes a web server (Tomcat), so the app runs with a single command.
**Decision:** Use the latest Spring Boot 4.x on Java 21.
**Why:** Spring Boot 3.5's free support ended in June 2026, so starting a new project on it would mean no security fixes. Java 21 is a long-term-support (LTS) release that all our tools support.
**Trade-off:** Fewer tutorials target Spring Boot 4 than 3, but the core concepts are the same.

## 003: Maven with the Maven Wrapper
**Date:** 2026-12-17
**What it is:** A *build tool* downloads the libraries your project needs, compiles the code, runs the tests and packages everything into one runnable `.jar` file. Maven reads all of this from `pom.xml`. The *Maven Wrapper* (`./mvnw`) is a small script in the repo that downloads the exact Maven version the project pins, so nobody needs to install Maven.
**Decision:** Use Maven (not Gradle), always run through `./mvnw`.
**Why:** Maven's fixed structure is predictable and easy to read; it is the most common choice in Java job postings and tutorials. The wrapper guarantees my laptop and CI build with the same Maven version.
**Trade-off:** Gradle is faster and more flexible, but has more to learn. Speed doesn't matter at this project's size.

## 004: PostgreSQL 17 in Docker Compose for local development
**Date:** 2026-12-17
**Decision:** Run Postgres in a container defined in `compose.yaml`, pinned to `postgres:17-alpine`, with the port bound to `127.0.0.1` only and the password read from an untracked `.env` file.
**Why:** Anyone (and CI, and the server) can start the identical database with one command, and nothing is installed on the laptop itself. Pinning the version prevents surprise upgrades; binding to localhost keeps the database off the local network.
**Trade-off:** Docker must be running to develop. Postgres 18 is newer but changed its data directory layout; 17 is fully supported for years.

## 005: Flyway owns the schema; Hibernate only validates
**Date:** 2026-12-17
**Decision:** All schema changes are versioned SQL files run by Flyway (`V1__…sql`, `V2__…sql`). Hibernate is set to `ddl-auto=validate`: it checks the Java entities match the tables and refuses to start if not, but never changes the database. `open-in-view` is turned off.
**Why:** Schema changes must be reviewed, repeatable and identical in every environment. Letting Hibernate change tables automatically can silently damage production data. Turning off open-in-view stops hidden database queries during JSON rendering, which hide N+1 query bugs.
**Trade-off:** Every schema change needs a hand-written SQL migration.

## 006: Money is stored as integer cents; rounding uses the largest remainder method
**Date:** 2026-12-18
**Decision:** All amounts are `BIGINT` minor units (Rs. 12.50 = `1250`) and `long` in Java. Never `double`/`float`. Shares are whole numbers. When an amount doesn't divide exactly, everyone gets the rounded-down amount and the leftover cents are handed out one at a time by a fixed rule (largest dropped fraction first, ties by member ID).
**Why:** Floating point can't represent many decimal values exactly (`0.1 + 0.2 ≠ 0.3`), and splits like 1,000 ÷ 3 have no exact answer. Integer math keeps every step exact, rounding happens in exactly one place, and every expense's entries sum to exactly zero. The fixed rule means the same expense always splits the same way.
**Trade-off:** Amounts must be converted to and from rupees at the API edge.

## 007: Member balances can be negative
**Date:** 2026-12-18
**Decision:** The original rule "user accounts can never go negative" is removed. A negative balance means "owes money to the group".
**Why:** In a wallet, a negative balance is an overdraft (a bug). In an expense splitter, it's the normal, expected state.
**Trade-off:** Pessimistic locking no longer has a natural use. If an optional group "kitty" (shared pot) is added, the no-negative rule applies to the kitty only.

## 008: The ledger is append-only; corrections are reversals
**Date:** 2026-12-18
**Decision:** Entries are never updated or deleted, enforced by the database, not only by Java code. A mistake is fixed with a reversal (a new transaction with every entry flipped). An "Edit" in the app is a reversal plus a new expense, shown as "edited". Each transaction can be reversed at most once.
**Why:** In a group of friends, trust matters more than security: nobody can quietly delete what they owe, and the history always shows who changed what and when. Append-only data also makes offline syncing simpler, because two phones adding expenses rarely conflict.
**Trade-off:** The tables only grow, and a whole group can still be deleted by its members (their data, their choice).

## 009: No login. Invite link + approval + device tokens
**Date:** 2026-12-18
**Decision:** No accounts or passwords. A group's invite link (shared on WhatsApp) lets someone *request* to join; any existing member approves, and the creator is notified who approved. On joining, the phone receives a random device token, which the server stores only as a SHA-256 hash and sends as an HttpOnly cookie. A person who loses their phone or clears their browser can "reclaim my name", which also needs approval. A separate view-only link shows balances without joining.
**Why:** Friends won't sign up for an app to split a dinner. Hashing means a stolen database copy contains no usable tokens; a fast hash is enough because tokens are long and random (unlike human passwords, which need slow hashes like bcrypt). An HttpOnly cookie can't be read by malicious scripts and isn't wiped by Safari's 7-day limit on script-written storage.
**Trade-off:** Identity is tied to a device rather than a person. Passkeys could be added later.

## 010: Pending settle-ups stay outside the ledger
**Date:** 2026-12-18
**Decision:** "Kasun paid Bigun Rs. 585" is stored as a settlement request (PENDING → CONFIRMED or REJECTED). Only when the receiver confirms are the ledger entries created, in the same database transaction as marking it confirmed.
**Why:** The ledger records only facts. A pending payment is a claim; putting it in the ledger would show wrong balances and require reversals when rejected.
**Trade-off:** Balances only change after the receiver acts.

## 011: The phone generates the transaction ID (idempotency key)
**Date:** 2026-12-18
**Decision:** The client creates a UUID for each new expense before sending it. That ID is the transaction's primary key. A request hash is also stored: the same ID with the same content returns the original result; the same ID with different content is rejected (409).
**Why:** On a weak mobile connection, requests time out and get retried. A client-generated ID makes retries safe and enables an offline queue.
**Trade-off:** The server must validate that IDs are well-formed UUIDs and never trust them for anything else.

## 012: Every split is stored as an itemized bill
**Date:** 2026-12-18
**Decision:** Equal, shares and itemized splits all use one model: an expense has one or more items, each item has integer shares per member. Equal is one item where everyone has 1 share. Each item also stores its `split_mode` so the app can display "Equal".
**Why:** One code path means one rounding function, one way to explain a balance, and one set of tests. Fewer paths, fewer bugs.
**Trade-off:** A few extra rows for simple expenses; negligible at this scale.