from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncEngine


async def ensure_phase3_column_compat(engine: AsyncEngine) -> None:
    """Safely adds new Phase 3 columns when booting against an existing database."""
    alter_specs: dict[str, list[tuple[str, str, str]]] = {
        "profiles": [
            ("token_version", "INTEGER NOT NULL DEFAULT 1", "INTEGER NOT NULL DEFAULT 1"),
        ],
        "user_preferences": [
            ("text_scale", "VARCHAR(16) NOT NULL DEFAULT 'default'", "TEXT NOT NULL DEFAULT 'default'"),
            ("reduce_motion", "BOOLEAN NOT NULL DEFAULT FALSE", "BOOLEAN NOT NULL DEFAULT FALSE"),
            ("language_code", "VARCHAR(16) NOT NULL DEFAULT 'en'", "TEXT NOT NULL DEFAULT 'en'"),
            ("app_lock_enabled", "BOOLEAN NOT NULL DEFAULT FALSE", "BOOLEAN NOT NULL DEFAULT FALSE"),
            ("auto_lock_timing", "VARCHAR(32) NOT NULL DEFAULT 'immediately'", "TEXT NOT NULL DEFAULT 'immediately'"),
            ("notification_preferences", "JSON NOT NULL DEFAULT '{}'", "JSONB NOT NULL DEFAULT '{}'::jsonb"),
            ("privacy_preferences", "JSON NOT NULL DEFAULT '{}'", "JSONB NOT NULL DEFAULT '{}'::jsonb"),
            ("version", "INTEGER NOT NULL DEFAULT 1", "INTEGER NOT NULL DEFAULT 1"),
        ],
        "support_tickets": [
            ("ticket_ref", "VARCHAR(40)", "TEXT NULL"),
            ("issue_type", "VARCHAR(80) NOT NULL DEFAULT 'General Inquiry'", "TEXT NOT NULL DEFAULT 'General Inquiry'"),
            ("status", "VARCHAR(32) NOT NULL DEFAULT 'Open'", "TEXT NOT NULL DEFAULT 'Open'"),
            ("last_snippet", "TEXT NOT NULL DEFAULT ''", "TEXT NOT NULL DEFAULT ''"),
            ("unread_replies", "INTEGER NOT NULL DEFAULT 0", "INTEGER NOT NULL DEFAULT 0"),
            ("attachment_count", "INTEGER NOT NULL DEFAULT 0", "INTEGER NOT NULL DEFAULT 0"),
            ("device_info", "JSON NOT NULL DEFAULT '{}'", "JSONB NOT NULL DEFAULT '{}'::jsonb"),
            ("rating", "INTEGER", "INTEGER NULL"),
            ("rating_comment", "TEXT NOT NULL DEFAULT ''", "TEXT NOT NULL DEFAULT ''"),
            ("idempotency_key", "VARCHAR(120)", "TEXT NULL"),
            ("updated_at", "DATETIME", "TIMESTAMPTZ NOT NULL DEFAULT NOW()"),
        ],
        "medical_records": [
            ("notes", "TEXT NOT NULL DEFAULT ''", "TEXT NOT NULL DEFAULT ''"),
            ("tags", "JSON NOT NULL DEFAULT '[]'", "JSONB NOT NULL DEFAULT '[]'::jsonb"),
            ("status", "VARCHAR(32) NOT NULL DEFAULT 'active'", "TEXT NOT NULL DEFAULT 'active'"),
            ("is_demo", "BOOLEAN NOT NULL DEFAULT FALSE", "BOOLEAN NOT NULL DEFAULT FALSE"),
            ("version", "INTEGER NOT NULL DEFAULT 1", "INTEGER NOT NULL DEFAULT 1"),
        ],
    }

    async with engine.begin() as conn:
        dialect = engine.dialect.name
        if dialect == "sqlite":
            for table, cols in alter_specs.items():
                rows = (await conn.execute(text(f"PRAGMA table_info({table})"))).fetchall()
                existing = {r[1] for r in rows}
                for col_name, sqlite_def, _pg_def in cols:
                    if col_name not in existing:
                        await conn.execute(
                            text(f"ALTER TABLE {table} ADD COLUMN {col_name} {sqlite_def}")
                        )
        elif dialect == "postgresql":
            for table, cols in alter_specs.items():
                for col_name, _sqlite_def, pg_def in cols:
                    await conn.execute(
                        text(
                            f"ALTER TABLE public.{table} "
                            f"ADD COLUMN IF NOT EXISTS {col_name} {pg_def}"
                        )
                    )
