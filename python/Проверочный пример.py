"""Чтение учебного заёмщика через параметризованный запрос."""
import json
import os
import psycopg
from psycopg.rows import dict_row
from db_access import borrower
with psycopg.connect(os.environ["DATABASE_URL"], row_factory=dict_row) as con:
    con.execute("SET TRANSACTION READ ONLY")
    row = borrower(con, 10000091)
result = {key: str(row[key]) for key in ['borrower_id', 'revenue', 'debt', 'risk_level']}
print(json.dumps(result,ensure_ascii=False,indent=2))
