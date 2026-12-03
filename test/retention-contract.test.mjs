import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const migration=readFileSync(new URL('../supabase/migrations/202612040001_flames_opt_in_retention.sql',import.meta.url),'utf8');
test('new consent may retain records indefinitely but legacy expiry remains',()=>{
 assert.match(migration,/p_consent_version not in \('2026-10-25','2026-12-04'\)/);
 assert.match(migration,/p_consent_version='2026-12-04' then 'infinity'::timestamptz/);
 assert.match(migration,/else now\(\)\+interval '90 days'/);
 assert.match(migration,/else now\(\)\+interval '30 days'/);
});
test('historical sessions are not blanket-updated',()=>{
 assert.doesNotMatch(migration,/update flames\.sessions\s+set records_expires_at/i);
 assert.match(migration,/where flames\.sessions\.deletion_token_hash=excluded\.deletion_token_hash/);
});
test('no project-wide role grants in consent migration',()=>{
 assert.match(migration,/grant execute on function flames\.delete_session_data\(uuid,text\) to flames_public_submitter/);
 assert.doesNotMatch(migration,/grant .* to (?:anon|authenticated|public|service_role)/i);
});
