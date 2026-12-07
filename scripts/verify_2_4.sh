#!/bin/bash
# 2.4 verification: privileged DB actions by sec_admin (INSERT+DELETE+UPDATE) + artifacts to results/.
RES=/workspaces/soc-lab2/results
PSQL() { docker exec soc-postgres bash -c "PGPASSWORD=secret psql -U sec_admin -d soclab -c \"$1\""; }
{
  echo "=== $(date -u +%FT%TZ) 2.4 verify: sec_admin INSERT+DELETE+UPDATE on loan_contracts ==="
  PSQL "INSERT INTO loan_contracts (contract_no,client_name,amount,status) VALUES ('LN-DEL-'||floor(random()*100000)::int,'Del Target',1000,'active')"
  PSQL "INSERT INTO loan_contracts (contract_no,client_name,amount,status) VALUES ('LN-UPD-'||floor(random()*100000)::int,'Upd Target',2000,'active')"
  PSQL "DELETE FROM loan_contracts WHERE contract_no LIKE 'LN-DEL-%'"
  PSQL "UPDATE loan_contracts SET status='closed' WHERE contract_no LIKE 'LN-UPD-%'"
  echo "=== remaining rows ==="
  PSQL "SELECT id,contract_no,status FROM loan_contracts ORDER BY id"
} 2>&1 | tee "$RES/psql_2.4.log"
