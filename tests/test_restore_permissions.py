"""Проверки прав после восстановления учебной базы. Изменения откатываются."""
import os
from pathlib import Path
import unittest

import psycopg

ROLES_SQL = (Path(__file__).resolve().parents[1] / 'sql' / 'roles.sql').read_text(encoding='utf8')


class RestorePermissionsTests(unittest.TestCase):
    def setUp(self):
        self.con = psycopg.connect(os.environ['DATABASE_URL'])
        self.addCleanup(self.con.close)
        self.addCleanup(self.con.rollback)

    def test_repeated_application_keeps_access_boundaries(self):
        self.con.execute(ROLES_SQL)
        self.con.execute(ROLES_SQL)
        with self.con.transaction():
            self.con.execute('SET LOCAL ROLE credit_analyst')
            self.con.execute('SELECT * FROM mart.v_borrower_summary LIMIT 1')
            self.con.execute('RESET ROLE')
        with self.assertRaises(psycopg.errors.InsufficientPrivilege):
            with self.con.transaction():
                self.con.execute('SET LOCAL ROLE credit_analyst')
                self.con.execute('SELECT * FROM private.guarantor LIMIT 1')
        with self.assertRaises(psycopg.errors.InsufficientPrivilege):
            with self.con.transaction():
                self.con.execute('SET LOCAL ROLE credit_admin')
                self.con.execute('DELETE FROM audit.audit_log WHERE false')

    def test_login_collision_is_rejected_without_changing_role(self):
        self.con.execute('ALTER ROLE credit_analyst LOGIN')
        with self.assertRaises(psycopg.errors.ObjectNotInPrerequisiteState):
            with self.con.transaction():
                self.con.execute(ROLES_SQL)
        self.assertTrue(self.con.execute(
            "SELECT rolcanlogin FROM pg_roles WHERE rolname='credit_analyst'"
        ).fetchone()[0])

    def test_inherited_privileges_are_rejected(self):
        self.con.execute('GRANT loan_committee TO credit_analyst')
        with self.assertRaises(psycopg.errors.ObjectNotInPrerequisiteState):
            with self.con.transaction():
                self.con.execute(ROLES_SQL)


if __name__ == '__main__':
    unittest.main(verbosity=2)
