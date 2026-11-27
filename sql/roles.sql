-- Four separate NOLOGIN roles. Assign real LOGIN users outside version control.
-- Roles belong to the cluster and may already exist when restoring another database.
-- Reuse only unprivileged group roles; do not silently repurpose a login or admin role.
DO $roles$
DECLARE
    role_name text;
    existing_role record;
BEGIN
    FOREACH role_name IN ARRAY ARRAY['credit_analyst','credit_operator','loan_committee','credit_admin']
    LOOP
        SELECT oid,rolcanlogin,rolsuper,rolcreatedb,rolcreaterole,rolreplication,rolbypassrls
        INTO existing_role FROM pg_roles WHERE rolname=role_name;
        IF NOT FOUND THEN
            EXECUTE format('CREATE ROLE %I NOLOGIN',role_name);
        ELSIF existing_role.rolcanlogin OR existing_role.rolsuper
            OR existing_role.rolcreatedb OR existing_role.rolcreaterole
            OR existing_role.rolreplication OR existing_role.rolbypassrls
            OR EXISTS (SELECT 1 FROM pg_auth_members WHERE member=existing_role.oid)
        THEN
            RAISE EXCEPTION 'Role % already exists with login, elevated privileges or inherited membership; inspect it before applying project permissions.',role_name
                USING ERRCODE='55000';
        END IF;
    END LOOP;
END
$roles$;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA credit,private,mart,audit FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA credit,audit FROM PUBLIC;
GRANT USAGE ON SCHEMA mart TO credit_analyst;
GRANT SELECT ON mart.v_borrower_summary,mart.mv_credit_risk TO credit_analyst;
GRANT USAGE ON SCHEMA credit,private,mart TO credit_operator,loan_committee;
GRANT SELECT ON ALL TABLES IN SCHEMA credit,private,mart TO credit_operator,loan_committee;
GRANT INSERT,UPDATE ON credit.loan_contract,private.guarantor,private.guarantee TO credit_operator;
GRANT EXECUTE ON FUNCTION credit.credit_risk(bigint,integer) TO loan_committee,credit_operator;
GRANT USAGE ON SCHEMA credit,private,mart,audit TO credit_admin;
GRANT SELECT,INSERT,UPDATE,DELETE ON ALL TABLES IN SCHEMA credit,private TO credit_admin;
GRANT SELECT ON ALL TABLES IN SCHEMA mart,audit TO credit_admin;
GRANT USAGE,SELECT ON ALL SEQUENCES IN SCHEMA credit,private TO credit_admin;
GRANT EXECUTE ON FUNCTION credit.credit_risk(bigint,integer) TO credit_admin;
-- Admin is an application administrator, not a superuser or owner; audit cannot be altered.
ALTER DEFAULT PRIVILEGES IN SCHEMA credit,private,mart,audit REVOKE ALL ON TABLES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES IN SCHEMA credit,audit REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;
