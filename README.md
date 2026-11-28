# LifeOS

A small React + Vite personal dashboard for budgets, food journaling, tasks, workouts and sleep tracking. Supabase handles sign-in and stores each user's records behind PostgreSQL Row Level Security (RLS).

## What you need to do

1. Install Node.js (LTS) if it is not already on your computer.
2. In this folder, install the packages with `npm install`.
3. Create a Supabase project. In **Project Settings → API**, copy the Project URL and the public `anon` key. Do not use or share the `service_role` key.
4. In the Supabase **SQL Editor**, run all of `supabase/schema.sql`. This creates the tables, profile trigger and owner-only RLS policies. If your project already has the earlier LifeOS schema, run the updated file again to add the sleep tables and grants; its table and policy setup is safe to rerun.
5. Copy `.env.example` to `.env` and fill in `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`.
6. Start the local app with `npm run dev` and open the local URL Vite prints.
7. Create an account. If Supabase email confirmation is enabled, confirm the email before signing in. You can adjust this in Supabase **Authentication → Providers → Email** for a classroom demo.
8. Try two separate accounts by signing out and signing in with the other email. Every query is scoped by RLS, and the app clears its in-memory records on sign-out.

## Deploy it yourself on Vercel

1. Create a Git repository for this folder and push it to your Git provider.
2. In Vercel, import that repository. The Vite defaults are `npm run build` and `dist`.
3. Add `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` under the Vercel project's Environment Variables, then deploy.
4. In Supabase **Authentication → URL Configuration**, add the deployed site URL to the allowed redirect URLs (and set the site URL).
5. Open the public site and test registration, account switching, data entry and deletion on both accounts.

## Choices and current limits

- One active weekly or monthly budget per account. The budget period is stored for display; spending summaries include expenses from the budget start date onward.
- INR is used in the display. Change the currency in `src/App.jsx` if needed.
- Calorie entries are manually supplied estimates; they are not medical advice.
- Sleep schedules and journal entries are personal tracking tools. Sleep targets are user-selected and are not medical advice.
- Sleep data includes separate weekday/weekend bedtimes, wake-up times and target durations, plus journal entries and seven-day charts. Journal duration is calculated as time in bed (bedtime to wake-up). Night-sleep entries with a bedtime between midnight and noon are grouped under the previous day in charts; the actual bedtime date appears in parentheses in the journal. Entries from noon onward keep their actual date. Nap entries always keep their actual date and are excluded from sleep charts.
- Account switching is sign-out followed by sign-in. Passwords are handled by Supabase Auth and are never stored in app local storage.
- The project does not install packages, create a cloud project or deploy itself. Those are manual steps above.
