# Automatic plan updates

Change the plan on the computer, open BHealthy, and the new plan is there. The app
is given one private address, once. Each time it opens it looks there for a newer
plan file, checks it as it would any other, and puts it to use without a tap.

The first plan can come the same way. Importing a file by hand stays, for phones
with no address set. Everything else works as before, with or without a connection.

## What has to hold

1. A new plan needs no taps on the phone, unless something about it needs a
   decision.
2. A bad file, a computer that's off or a phone with no signal never changes the
   plan in use, slows the app down or blocks a workout.
3. History survives every update.
4. The plan is readable only by your own devices.

## The computer's side

Two copies of the plan are kept apart: the one being edited, and the one the phone
reads. The second sits alone in its own folder, so nothing else can be read
through the address, and the phone never sees a half-finished edit.

`tools/publish_plan.py <plan.json> <folder>` moves a plan from the first to the
second:

1. It runs `validate_plan.py`. A plan that fails is not published.
2. It compares the plan with the one already published and prints what changes:
   exercises added, dropped and renamed, and workouts changed.
3. It stops if an exercise kept its name but got a new id, since that would split
   its history. `--new-ids` publishes anyway.
4. It writes the file beside the old one, then swaps the two in one step, so a
   phone reading at that moment gets one whole version or the other.

The folder can be served by anything that gives it an `https` address with a valid
certificate. It's written for
[Tailscale Serve](https://tailscale.com/docs/reference/tailscale-cli/serve), which
shares a folder with your own devices only and starts again by itself after a
restart. The address and the folder stay out of this repo.

## Setting it up on the phone

The Plan card on the You tab gains a row, **Automatic updates**, reading "Off" or
"Checked today at 9:14 AM". It opens a sheet with one field for the address.

- **Turn on** reads the file at once. If it differs from the plan in use, the
  usual review shows what it holds and changes, with **Use this plan**; **Not now**
  leaves updates off. The address is saved only once a file has been read, so a
  mistyped one says so there and then.
- Only `https` addresses are accepted.
- When it's on, the sheet also has **Check now** and **Turn off**. Turning it off
  forgets the address and keeps the plan.

### The first plan

Before a plan is in, **Import your plan** on Home, Today, Train and You opens the
same sheet, worded for it: "Straight from your computer."

- **Get my plan** reads the file and opens the usual review. **Use this plan** saves
  the plan and the address together, so updates are on from the start.
- **Choose a file instead** closes the sheet and opens Files.
- **Not now**, an address that doesn't work and a file with mistakes each leave the
  app without a plan and updates off. The address stays in the field until the app is
  closed, so trying again doesn't mean typing it again.
- If automatic backups are already on, the field starts with that computer's address
  and `/plan/plan.json`.

After a reinstall this is rarely needed: a restored backup brings the plan, the log
and this address back together.

## When it looks

- When the app opens, and when it comes back to the front.
- When a session is finished or discarded.
- On **Check now**.

One check runs at a time, in the background, and gives up after 10 seconds. The
app opens on the plan it has and never waits for the check. There are no checks
while the app is closed: iOS decides if and when such work runs, so it couldn't be
relied on.

## What happens to the file

| What it finds | What the app does | What you see |
| --- | --- | --- |
| No answer, or not a file | Keeps the plan; looks again next time | Nothing; You shows when it last got through |
| The file it used last, or the plan already in use | Nothing | Nothing |
| A new plan | Puts it to use | "Plan updated · 1 added, 1 dropped" |
| A new plan while a session is open | Waits, then looks again after the session | Nothing until then |
| A new plan that needs a decision | Keeps the plan and asks | "Your new plan needs a look" |
| A file with mistakes | Keeps the plan | "Your new plan has a mistake in it" |
| A plan from a later format | Keeps the plan | "Your new plan needs a newer BHealthy" |

A plan **needs a decision** in two cases:

- an exercise keeps its name, ignoring capitals and spaces, but its id changed,
  which would split its history in two;
- the phase you're in is gone, so the app would move you to the plan's first.

It is also held back while the workout is on screen before its first set, so the
list being read can't change under you.

**The last action wins.** The app remembers the last published file it used. If
you import a different file by hand, that one stays until something new is
published.

**Choices made on the phone stay on the phone.** An update never writes to the
published file, and it keeps your gym, your weight steps and, once swaps are
built, any swap you chose to keep, for as long as the new plan still has the
exercises it names. A kept swap that no longer fits is dropped, and the notice
says so. How swaps are stored belongs to the live session's spec.

### The notice

One line in a `surface` strip above the tab bar, on whichever tab is open. It never
shows during a session. Tapping it opens the sheet that already exists for the
case: what changed, the review with **Use this plan**, or the list of problems.
Closing it hides it until the app next opens; a plan that still needs a look or
has a mistake says so again then.

What changed gains one group, **Workouts changed**, by name. Re-pairing two lifts
adds and drops nothing, so without it the sheet would say nothing had happened.

## Safety

- The file is treated like one from a stranger: the same check as a hand-picked
  file, and the 1 MB limit is applied while it downloads.
- The app sends a plain request, with no account, cookies or details about you.
  It follows no redirect to another host, and it contacts nothing until an address
  is set.
- Who can read the plan is decided by the private network, not by the app. The
  address is no secret to rely on, and must never be opened to the internet.
- A plan file never carries Health data, and logs never leave the phone this way.
  The link is one way: the phone only reads. Sending copies of the log is separate,
  and off until you turn it on; see [Automatic backups](automatic-backups.md).

## Data

The next free migration adds three columns to `settings`, all empty to start:

| Column | Holds |
| --- | --- |
| `plan_url` | The address; empty means off |
| `plan_checked_at` | When a file was last read from it |
| `plan_digest` | SHA-256 of the last published file put to use |

They travel in a backup, so a restored phone goes on updating. The new plan, its
exercises and the digest are saved in one transaction, by the import that exists
today. Every version stays stored, as now.

## Where the code goes

- **`CoreEngine`:** `PlanUpdate.weigh(...)`, a pure function that takes the plan in use,
  the checked file, the phase and whether a session is open, and answers with one
  row of the table above. `PlanChanges` gains the changed workouts and the changed
  ids.
- **`Persistence`:** the migration, and the digest saved with the import.
- **The app:** the download (`URLSession`, with no cache), the notice and the
  sheet. No new dependency.
- **`tools/`:** `publish_plan.py` and its tests.

## Not in this slice

- Going back to an earlier plan in the app. Publishing the old file again does it.
- Editing the plan on the phone.
- Sending logs to the computer. [Automatic backups](automatic-backups.md) do that.
- Updates while the app is closed, and notifications about them.

## Done when

- Engine tests cover every row of the table, both cases that need a decision, and
  a file published again after a different one was imported by hand.
- Storage tests cover the migration on a copy of an older database, and an import
  that fails part way leaving both the plan and the digest as they were.
- The publish tool's tests cover a plan that fails, a changed id, and a swap that
  leaves no partial file.
- On the iPhone:
  - a published change shows up on opening the app, at home and on cellular;
  - with the private network off, the app opens as fast as before;
  - a change published during a session arrives after Finish;
  - a broken file leaves the plan alone and lists its problems.

## How this was chosen

**A private address, not a cloud folder.** A synced folder such as iCloud Drive
would work with the computer asleep. But a plan can hold notes about injuries and
habits, and personal health information stays out of iCloud in this project. The
cost is that the computer must be on and the phone connected to the private
network when the app opens.

**Not a shared Windows folder.** iOS can open one through Files, but the app would
have to keep its permission to a network folder between launches, which isn't
dependable, and the computer's password would sit on the phone.

**Applied without asking.** The import by hand always shows a review, because it
can catch an id changed by mistake. Here the publish tool checks for that first and
the app checks again, so only a plan with that problem has to stop and ask.

**The computer first, for the first plan too.** The plan is made on the computer, so
that's where the main button looks, and picking a file is the way around it. A fourth
button, **Get it from your computer**, would have crowded a first screen and hidden the
usual way among the others. One button for both the plan and the backup would need one
address for two programs that are served separately.

**Checked when the app opens, not pushed.** A push would need Apple's paid program
and a server. A plan only matters once the app is open.

[Decision record 3](../adr/0003-plan-updates-over-a-private-address.md) keeps the
short version.
