#!/usr/bin/env python3
"""
Minimal interactive DuckDB shell on the dev database.

The session is pinned to UTC so timestamp literals typed here mean the same
thing they mean inside dbt. Without it the shell uses the system zone and a
manual check silently disagrees with the models by the zone offset.
"""

import sys
from pathlib import Path

import duckdb

DB = Path(__file__).resolve().parent.parent / "dev.duckdb"


def main() -> int:
    if not DB.is_file():
        print(f"missing {DB} - run make build-offline first")
        return 1

    con = duckdb.connect(str(DB))
    con.execute("SET TimeZone='UTC'")

    print(f"duckdb {duckdb.__version__} on {DB} (TimeZone=UTC)")
    print("end statements with ';', Ctrl-D to exit\n")

    buffer = []
    while True:
        try:
            line = input("duckdb> " if not buffer else "   ...> ")
        except (EOFError, KeyboardInterrupt):
            print()
            break
        if not line.strip():
            continue
        buffer.append(line)
        if not line.rstrip().endswith(";"):
            continue

        sql = "\n".join(buffer)
        buffer = []
        try:
            result = con.execute(sql)
            if result.description:
                print("\t".join(d[0] for d in result.description))
                for row in result.fetchall():
                    print("\t".join("" if v is None else str(v) for v in row))
        except Exception as exc:
            print(f"error: {exc}")

    con.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
