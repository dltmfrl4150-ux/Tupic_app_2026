/**
 * Minimal in-memory D1 stand-in for unit tests (not a full SQL engine).
 * Supports the statements used by entitlements/quota/rate_limit/fetch_lock.
 */

type Row = Record<string, unknown>;

export class MemoryD1 {
  entitlements = new Map<string, Row>();
  monthlyUsage = new Map<string, Row>();
  importReservations = new Map<string, Row>();
  youtubeDailyQuota = new Map<string, Row>();
  fetchLocks = new Map<string, Row>();
  rateLimits = new Map<string, Row>();

  prepare(sql: string): MemoryStatement {
    return new MemoryStatement(this, sql);
  }

  async batch(statements: MemoryStatement[]): Promise<unknown[]> {
    const out = [];
    for (const s of statements) out.push(await s.run());
    return out;
  }
}

class MemoryStatement {
  private binds: unknown[] = [];

  constructor(
    private db: MemoryD1,
    private sql: string,
  ) {}

  bind(...args: unknown[]): MemoryStatement {
    this.binds = args;
    return this;
  }

  async first<T>(): Promise<T | null> {
    const rows = this.executeSelect();
    return (rows[0] as T) ?? null;
  }

  async all<T>(): Promise<{ results: T[] }> {
    return { results: this.executeSelect() as T[] };
  }

  async run(): Promise<{ meta: { changes: number } }> {
    const sql = normalize(this.sql);
    const b = this.binds;

    if (sql.startsWith('INSERT INTO entitlements')) {
      const uid = String(b[0]);
      if (!this.db.entitlements.has(uid)) {
        this.db.entitlements.set(uid, {
          uid,
          plan: 'FREE',
          updated_at: b[1],
        });
        return changes(1);
      }
      return changes(0);
    }

    if (sql.startsWith('INSERT INTO monthly_usage')) {
      const key = `${b[0]}|${b[1]}`;
      if (!this.db.monthlyUsage.has(key)) {
        this.db.monthlyUsage.set(key, {
          uid: b[0],
          month_key: b[1],
          playlist_imports: 0,
          reserved_imports: 0,
          updated_at: b[2],
        });
        return changes(1);
      }
      return changes(0);
    }

    if (
      sql.includes('UPDATE monthly_usage') &&
      sql.includes('reserved_imports = reserved_imports + 1')
    ) {
      const key = `${b[1]}|${b[2]}`;
      const limit = Number(b[3]);
      const row = this.db.monthlyUsage.get(key);
      if (!row) return changes(0);
      const used = Number(row.playlist_imports);
      const reserved = Number(row.reserved_imports);
      if (used + reserved >= limit) return changes(0);
      row.reserved_imports = reserved + 1;
      row.updated_at = b[0];
      return changes(1);
    }

    if (
      sql.includes('UPDATE monthly_usage') &&
      sql.includes('playlist_imports = playlist_imports + 1')
    ) {
      const key = `${b[1]}|${b[2]}`;
      const row = this.db.monthlyUsage.get(key);
      if (!row) return changes(0);
      row.playlist_imports = Number(row.playlist_imports) + 1;
      row.reserved_imports = Math.max(Number(row.reserved_imports) - 1, 0);
      row.updated_at = b[0];
      return changes(1);
    }

    if (
      sql.includes('UPDATE monthly_usage') &&
      sql.includes('reserved_imports = MAX(reserved_imports - 1, 0)') &&
      !sql.includes('playlist_imports = playlist_imports + 1')
    ) {
      const key = `${b[1]}|${b[2]}`;
      const row = this.db.monthlyUsage.get(key);
      if (!row) return changes(0);
      row.reserved_imports = Math.max(Number(row.reserved_imports) - 1, 0);
      row.updated_at = b[0];
      return changes(1);
    }

    if (sql.startsWith('INSERT INTO import_reservations')) {
      const key = String(b[0]);
      if (this.db.importReservations.has(key)) {
        throw new Error('UNIQUE constraint failed');
      }
      this.db.importReservations.set(key, {
        idempotency_key: b[0],
        uid: b[1],
        month_key: b[2],
        playlist_id: b[3],
        status: 'reserved',
        created_at: b[4],
        updated_at: b[5],
      });
      return changes(1);
    }

    if (sql.startsWith('DELETE FROM import_reservations')) {
      const key = String(b[0]);
      return changes(this.db.importReservations.delete(key) ? 1 : 0);
    }

    if (
      sql.includes('UPDATE import_reservations') &&
      sql.includes("status = 'committed'")
    ) {
      const key = String(b[1]);
      const row = this.db.importReservations.get(key);
      if (!row || row.status !== 'reserved') return changes(0);
      row.status = 'committed';
      row.updated_at = b[0];
      return changes(1);
    }

    if (
      sql.includes('UPDATE import_reservations') &&
      sql.includes("status = 'released'")
    ) {
      const key = String(b[1]);
      const row = this.db.importReservations.get(key);
      if (!row || row.status !== 'reserved') return changes(0);
      row.status = 'released';
      row.updated_at = b[0];
      return changes(1);
    }

    if (sql.startsWith('INSERT INTO youtube_daily_quota')) {
      const key = String(b[0]);
      if (!this.db.youtubeDailyQuota.has(key)) {
        this.db.youtubeDailyQuota.set(key, {
          day_key: b[0],
          used_units: 0,
          reserved_units: 0,
          updated_at: b[1],
        });
        return changes(1);
      }
      return changes(0);
    }

    if (
      sql.includes('UPDATE youtube_daily_quota') &&
      sql.includes('reserved_units = reserved_units +')
    ) {
      const units = Number(b[0]);
      const dayKey = String(b[2]);
      const soft = Number(b[4]);
      const row = this.db.youtubeDailyQuota.get(dayKey);
      if (!row) return changes(0);
      const used = Number(row.used_units);
      const reserved = Number(row.reserved_units);
      if (used + reserved + units > soft) return changes(0);
      row.reserved_units = reserved + units;
      row.updated_at = b[1];
      return changes(1);
    }

    if (
      sql.includes('UPDATE youtube_daily_quota') &&
      sql.includes('used_units = used_units +')
    ) {
      const units = Number(b[0]);
      const dayKey = String(b[3]);
      const row = this.db.youtubeDailyQuota.get(dayKey);
      if (!row) return changes(0);
      row.used_units = Number(row.used_units) + units;
      row.reserved_units = Math.max(
        Number(row.reserved_units) - Number(b[1]),
        0,
      );
      row.updated_at = b[2];
      return changes(1);
    }

    if (
      sql.includes('UPDATE youtube_daily_quota') &&
      sql.includes('reserved_units = MAX(reserved_units -') &&
      !sql.includes('used_units = used_units +')
    ) {
      const units = Number(b[0]);
      const dayKey = String(b[2]);
      const row = this.db.youtubeDailyQuota.get(dayKey);
      if (!row) return changes(0);
      row.reserved_units = Math.max(Number(row.reserved_units) - units, 0);
      row.updated_at = b[1];
      return changes(1);
    }

    if (sql.startsWith('INSERT INTO fetch_locks')) {
      const key = String(b[0]);
      if (this.db.fetchLocks.has(key)) throw new Error('UNIQUE constraint failed');
      this.db.fetchLocks.set(key, {
        lock_key: b[0],
        owner: b[1],
        expires_at: b[2],
      });
      return changes(1);
    }

    if (sql.startsWith('DELETE FROM fetch_locks WHERE expires_at')) {
      let n = 0;
      for (const [k, v] of this.db.fetchLocks) {
        if (Number(v.expires_at) < Number(b[0])) {
          this.db.fetchLocks.delete(k);
          n += 1;
        }
      }
      return changes(n);
    }

    if (sql.startsWith('DELETE FROM fetch_locks WHERE lock_key = ? AND owner')) {
      const row = this.db.fetchLocks.get(String(b[0]));
      if (row && row.owner === b[1]) {
        this.db.fetchLocks.delete(String(b[0]));
        return changes(1);
      }
      return changes(0);
    }

    if (sql.startsWith('DELETE FROM fetch_locks WHERE lock_key = ?')) {
      return changes(this.db.fetchLocks.delete(String(b[0])) ? 1 : 0);
    }

    if (sql.startsWith('INSERT INTO rate_limits')) {
      const key = `${b[0]}|${b[1]}`;
      if (!this.db.rateLimits.has(key)) {
        this.db.rateLimits.set(key, { uid: b[0], window_key: b[1], count: 0 });
        return changes(1);
      }
      return changes(0);
    }

    if (sql.includes('UPDATE rate_limits')) {
      const key = `${b[0]}|${b[1]}`;
      const limit = Number(b[2]);
      const row = this.db.rateLimits.get(key);
      if (!row) return changes(0);
      if (Number(row.count) >= limit) return changes(0);
      row.count = Number(row.count) + 1;
      return changes(1);
    }

    if (sql.startsWith('DELETE FROM rate_limits')) {
      let n = 0;
      for (const [k, v] of this.db.rateLimits) {
        if (String(v.window_key) < String(b[0])) {
          this.db.rateLimits.delete(k);
          n += 1;
        }
      }
      return changes(n);
    }

    return changes(0);
  }

  private executeSelect(): Row[] {
    const sql = normalize(this.sql);
    const b = this.binds;

    if (sql.startsWith('SELECT plan FROM entitlements')) {
      const row = this.db.entitlements.get(String(b[0]));
      return row ? [{ plan: row.plan }] : [];
    }

    if (sql.includes('FROM monthly_usage')) {
      const key = `${b[0]}|${b[1]}`;
      const row = this.db.monthlyUsage.get(key);
      return row
        ? [
            {
              playlist_imports: row.playlist_imports,
              reserved_imports: row.reserved_imports,
            },
          ]
        : [];
    }

    if (sql.includes('FROM import_reservations WHERE idempotency_key')) {
      const row = this.db.importReservations.get(String(b[0]));
      return row
        ? [{ status: row.status, playlist_id: row.playlist_id }]
        : [];
    }

    if (
      sql.includes('FROM import_reservations') &&
      sql.includes("status = 'reserved'")
    ) {
      const out: Row[] = [];
      for (const row of this.db.importReservations.values()) {
        if (
          row.uid === b[0] &&
          row.month_key === b[1] &&
          row.status === 'reserved' &&
          String(row.created_at) < String(b[2])
        ) {
          out.push({ idempotency_key: row.idempotency_key });
        }
      }
      return out;
    }

    if (sql.includes('FROM fetch_locks WHERE lock_key')) {
      const row = this.db.fetchLocks.get(String(b[0]));
      return row ? [{ owner: row.owner, expires_at: row.expires_at }] : [];
    }

    return [];
  }
}

function normalize(sql: string): string {
  return sql.replace(/\s+/g, ' ').trim();
}

function changes(n: number): { meta: { changes: number } } {
  return { meta: { changes: n } };
}

export function asD1(db: MemoryD1): D1Database {
  return db as unknown as D1Database;
}
