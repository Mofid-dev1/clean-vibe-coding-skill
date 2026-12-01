# Database Engineering

Application code can be rewritten quickly; corrupted production data cannot. Design and
review the schema before implementing features. *(SQL examples follow PostgreSQL; adapt
syntax to your target database.)*

## 1. Schema-First Design

Before writing queries, list all entities, attributes, ownership boundaries, and
relationships. Review every proposed schema against three questions:
1. Can the **database itself** reject invalid or impossible states, or is enforcement only in app code?
2. Is every fact stored in **exactly one place**?
3. Can the primary application queries run without full table scans?

## 2. Keys, Constraints & Referential Integrity

Use `PRIMARY KEY`, `FOREIGN KEY`, `NOT NULL`, `UNIQUE`, and `CHECK` constraints
consistently — they protect data even when scripts, background jobs, or bugs bypass app logic.

- **Case-insensitive uniqueness:** enforce email uniqueness with a functional unique index:
  `CREATE UNIQUE INDEX users_email_lower_key ON users (lower(email));`
- **Multi-tenant ownership enforcement:** use composite foreign keys (e.g., `UNIQUE (tenant_id, id)`
  on parent tables and `FOREIGN KEY (tenant_id, parent_id) REFERENCES parent (tenant_id, id)`)
  so the database physically refuses cross-user/cross-tenant references.
- **State & timestamp invariants:** bind closed state sets with `CHECK (status IN (...))` or
  an enum, and couple states to their timestamps (e.g., `CHECK ((status = 'paid') = (paid_at IS NOT NULL))`,
  and similarly enforce `sent_at` / `cancelled_at` invariants where applicable).
- **Idempotency keys:** enforce natural uniqueness (e.g., `UNIQUE (entity_id, scheduled_for)`)
  so retried jobs or duplicate requests cannot insert duplicate rows.
- **Soft deletion:** use a nullable timestamp (`archived_at timestamptz`) when historical
  records (such as invoices or audit logs) must remain intact.

### Auditing `ON DELETE` Paths
Choose `ON DELETE` deliberately per relationship:
- `ON DELETE CASCADE` for strictly dependent child rows that cannot exist alone (e.g., line items).
- `ON DELETE RESTRICT` for independent historical records that must never vanish silently.
- **Check full deletion chains for conflicts:** verify that an ancestor `ON DELETE CASCADE`
  does not collide with a descendant `ON DELETE RESTRICT` (for example, `users → clients
  (CASCADE)` combined with `clients → invoices (RESTRICT)` causes `DELETE FROM users` to
  fail at runtime whenever invoices exist). Decide deletion semantics explicitly
  (soft-delete users, cascade consistently, or perform explicit ordered deletion in a
  transaction) and keep ER diagrams synchronized with SQL migrations.

## 3. Types, Normalization & Aggregates

- **Monetary values:** store money as integer minor units (e.g., cents) or fixed-scale
  `numeric`, never floating-point types. Prefer `bigint` for prices/totals and cast to
  `bigint` before multiplying (`quantity::bigint * unit_price_cents`) to prevent 32-bit
  integer overflow.
- **Computed aggregates on optional children:** use `LEFT JOIN` with `COALESCE(SUM(...), 0)`
  so parent rows with zero children are preserved rather than silently dropped by `INNER JOIN`.
- **Timestamps:** always use timezone-aware timestamps (`timestamptz`).
- **Fixed-code strings:** prefer `text` with a `CHECK (length(col) = 3)` constraint over
  blank-padded `char(n)`.
- **Schema YAGNI:** do not add columns for explicitly out-of-scope features.
- **Intentional denormalization:** compute derived values by default. Only store a copied
  or derived snapshot when justified by measured performance or historical immutability
  (e.g., billing address snapshot at send time), and document the reason in `docs/decisions/`.

## 4. Indexing & Query Discipline

- Index columns used frequently in `WHERE`, `JOIN`, and `ORDER BY` clauses.
- Remember PostgreSQL does **not** automatically index the referencing side of a foreign key;
  add those indexes explicitly when queried.
- For composite indexes, place **equality columns before range/sort columns**
  (e.g., `(user_id, status, due_date)`).
- Avoid speculative "index everything" habits — every index slows down writes.
- Verify hot queries with `EXPLAIN ANALYZE` on realistic row counts; measure before optimizing.
- Eliminate **N+1 queries** using a single `JOIN` or batched lookup (`WHERE id = ANY($1)`).
- Avoid `SELECT *`; project only required columns.

## 5. Migrations & Atomic Transactions

### Immutable Migration Rules
- All schema changes happen exclusively through numbered, version-controlled migration files.
- Never let an AI run ad hoc DDL directly against a database; review every migration line-by-line first.
- Never modify a migration that has already been applied anywhere — add a new migration instead.
- Keep migrations small, test them against a copy of realistic data, back up production first,
  and run migrations as an explicit deploy step (never implicitly during app startup).

### 4-Step Expand/Contract (Parallel Change) for Live Tables
When adding a required (`NOT NULL`) column to a live table without downtime or lock hazards:
1. **Migration A:** add the new column as `NULLABLE`.
2. **Application code:** deploy code that writes values to the new column for all new/updated rows.
3. **Migration B:** backfill existing rows in safe batches.
4. **Migration C:** add the `NOT NULL` constraint (and validate cleanly).

### Atomic Transactions
Wrap any multi-table write (such as creating a parent record and its child items) inside a
single `BEGIN ... COMMIT` transaction with `ROLLBACK` on failure and connection release in
`finally`. Always bind values via parameterized placeholders (`$1`, `$2`), never string interpolation.

## 6. SQL-Backed Background Job Queues

When using a relational table to drive scheduled or retryable workers (e.g., notification emails):
- **Never** hold a `SELECT ... FOR UPDATE SKIP LOCKED` transaction open while calling
  external network APIs (this exhausts database connections and holds locks during slow I/O).
- **Never** close the lock transaction before claiming rows (concurrent workers will pick the
  same rows and send duplicates).
- **Use a short claim/lease pattern:**
  1. In a short transaction, claim eligible rows with `FOR UPDATE SKIP LOCKED` and immediately
     `UPDATE` them to `status = 'processing'`, `locked_at = now()`, `locked_by = $worker`.
  2. Perform external I/O (sending email, calling webhook) **outside** the database transaction.
  3. On success, mark `status = 'sent'` and `sent_at = now()` **only after** delivery succeeds.
  4. On failure, increment `attempts`, record `last_error` (without PII), and schedule
     `next_retry_at` with backoff — stopping permanently once `attempts >= max_attempts`.
  5. Reclaim stale leases where `status = 'processing'` and `locked_at < now() - interval '...'`.
- Re-check business invariants (e.g., parent is still unpaid/active) before sending, and
  document at-least-once vs. deduplication trade-offs in `docs/decisions/`.

## 7. Ten Common AI Database Pitfalls

| Pitfall | Risk | Remedy |
|---|---|---|
| Floating-point money | Rounding drift in totals | Integer minor units (`bigint`) or fixed-scale `numeric` |
| Missing foreign keys/checks | Orphaned and impossible rows | Enforce PK, FK, `NOT NULL`, `UNIQUE`, `CHECK` in SQL |
| Free-text status columns | Typos create invisible states | Closed `CHECK` list or enum |
| Unindexed foreign keys | Slow joins as data grows | Index queried FK referencing columns |
| Ad hoc schema edits | Environment drift, no history | Numbered, immutable migrations only |
| N+1 queries and `SELECT *` | High latency, wasted bandwidth | `JOIN` or `ANY($1)` batching; explicit column lists |
| JSON blobs for relational entities | Zero integrity, painful queries | Proper normalized tables for queried relations |
| Timezone-naive timestamps | Broken cross-region ordering | `timestamptz` everywhere |
| Blind `ON DELETE CASCADE` | Accidental history destruction | Explicit per-relationship policy + full path audit |
| Unmanaged stored totals | Totals drift out of sync | Compute via `LEFT JOIN` + `COALESCE`, or document snapshots |
