# Operations: backups, restore drill, incidents

Written for the person who looks after the school system (the super administrator or an IT helper). Plain steps; no step deletes data.

## 1. What must be backed up

| What | Where | Why |
|---|---|---|
| Database | Lovable Cloud (Supabase PostgreSQL) | All records: students, attendance, marks, invoices, payments, audit log |
| Private files | Storage buckets `student-documents`, `admission-documents`, `learning-resources` | Uploaded certificates, photos, worksheets |
| Public files | Storage bucket `public-assets` | Logo, notice attachments, gallery photos |
| Secrets | Lovable Cloud → Secrets | `RESEND_API_KEY`, `EMAIL_FROM`, `TURNSTILE_SECRET_KEY`, `NOTIFY_CRON_SECRET` (store a copy in a password manager, never in a document) |
| Code | GitHub repository connected to Lovable | Already versioned |

## 2. Backups

1. **Platform backups.** The project runs on Supabase (project `vmyibiquqoyqoruokxru`).
   - **Free plan:** no automatic backups, and the project is paused after about a week with little database activity. Resume it from the Supabase dashboard; a paused project can be restored for up to 1 year.
   - **Pro plan:** daily automatic backups kept for 7 days, and no pausing. Move to Pro once the school relies on the site day to day.
2. **Your own copy (every week, and before any big change).** Platform backups belong to the same provider, so keep an extra copy under the school's control.
   - **One-time setup:** install the PostgreSQL 17 command-line tools (PowerShell, then accept the Windows prompt):
     ```powershell
     winget install --id PostgreSQL.PostgreSQL.17 -e --override "--mode unattended --unattendedmodeui minimal --disable-components server,pgAdmin,stackbuilder"
     ```
     and link the project once with `npx supabase@latest link --project-ref vmyibiquqoyqoruokxru`.
   - **Each backup:** from `E:\KIISC`, run
     ```powershell
     powershell -ExecutionPolicy Bypass -File scripts\backup-db.ps1
     ```
     It asks for the database password (not stored) and writes a dated folder to `E:\KIISC-backups` with the table structure, all school data, login accounts, file records and the website images. Files in the private buckets (admission and student documents, learning resources) are not included yet; download them from the Supabase dashboard if any exist.
   - **Restore** into a new, empty Supabase project: run the migrations (`npx supabase@latest db push --remote`), then load `data-auth-storage.sql` and `data-public.sql` with `psql` as the `postgres` user. Practise this in the restore drill below before you need it.
   - **Files:** download the storage buckets from the dashboard (or with a tool you have tested) into a dated folder.
   - **Store the copy encrypted**, for example in an encrypted archive on an external drive kept in the office safe, and keep the last 12 monthly copies. These files contain children's personal data.
3. **Paper trail.** Before each copy, open **Admin → Security → Run checks** and save a screenshot of the record counts. You will compare against it after a restore.

## 3. Restore drill (every 6 months)

Practise on a **separate, empty test project**. Never restore over the live system.

1. Create a new, empty Supabase/Lovable Cloud project for the drill.
2. Restore the latest database copy into it:
   ```bash
   pg_restore --no-owner --dbname="$TEST_DATABASE_URL" kiisc-YYYY-MM-DD.dump
   ```
   Then upload the saved files into the same bucket names.
3. In the test project's SQL editor run:
   ```sql
   select * from public.integrity_report();  -- every "problems" value must be 0
   select * from public.data_fingerprint();  -- must match the screenshot taken before the backup
   ```
   `*_files_missing` checks above 0 mean the files were not restored. Other problems mean the copy is incomplete.
4. Sign in to the test project's site with a test account and open one student, one report card and one receipt.
5. Write the date, who did the drill, how long it took and any problems in the log below. Then delete the test project.

| Date | By | Duration | Result / problems |
|---|---|---|---|
| | | | |

## 4. When something goes wrong

- **A staff member lost their phone (two-step verification):**
  - A super administrator removes that person's authenticator factor in Lovable Cloud → Authentication → Users.
  - The person then sets up a new one at their next sign-in.
  - Check **Admin → Audit log** for unusual activity by that account.
- **Suspected account misuse:**
  - Deactivate the account in **Admin → Users & roles**. This blocks sign-in and all data access at once.
  - Review the audit log, including report exports.
- **The only super administrator is locked out:** in the SQL editor (database owner):
  ```sql
  update public.security_settings set require_staff_mfa = false;  -- temporary
  ```
  Then let them sign in and set up a new authenticator, and switch the requirement on again from **Admin → Security**.
- **Wrong data entered:** never delete records. Use the built-in corrections: payment reversal, invoice adjustment, marks or attendance correction requests. Each keeps history.
- **A data breach:** stop the cause first (deactivate accounts, rotate the exposed key in Lovable Cloud → Secrets). Record what happened and when. Inform the school management promptly, and take legal advice on any duty to notify affected families or authorities.
