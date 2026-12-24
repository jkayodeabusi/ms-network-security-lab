"""Counts yesterday's permits. The second language in this repo."""
import json
import sys


def count(rows):
    return {"total": len(rows), "public": sum(1 for r in rows if r["is_public"])}


if __name__ == "__main__":
    print(json.dumps(count(json.load(sys.stdin))))
