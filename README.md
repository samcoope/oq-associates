# OQ associate directory

A sign-up and profile page for OQ Consulting's network of associates. Associates sign in with an emailed link and keep their own profile up to date. OQ's directors see everyone, can search and filter, invite people, and export to a spreadsheet.

- `index.html` is the whole page, served by GitHub Pages.
- `setup.sql` creates the database tables and access rules in Supabase (Frankfurt region).

Associates can see and change only their own profile. People listed in the `team` table can see and change all profiles. To add or remove a director, edit that table in Supabase.
