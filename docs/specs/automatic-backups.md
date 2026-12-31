# Automatic backups

Finish a workout, and a copy of your log is saved on your own computer. It goes over
the same private network the [plan updates](plan-updates.md) use. If BHealthy is
deleted, or the phone is lost, install it again, give it the computer's address, and
everything comes back.

Exporting by hand stays, for a copy anywhere else and for phones with no address
set.

## What has to hold

1. Once it's set up, a backup needs no taps.
2. The copies outlive the app and the phone.
3. Nothing the app sends can remove or replace a copy. A fresh, empty install can't
   push out a year of training.
4. A copy that can't be sent never blocks a workout, is tried again by itself, and
   you can see that it's waiting.
5. Only you can send, list or read the copies, and none goes to iCloud.

## The computer's side

`tools/receive_backups.py <folder> --login <you>` is a small program that waits for
copies and saves them in a folder of their own, outside this repo and outside any
folder a cloud service syncs. It uses only Python's standard library.

- It listens on the computer itself and nowhere else.
  [Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve) passes
  requests on to it at `/backups/`, beside the plan's `/plan/`.
- It answers only you. Serve adds the sender's login to each request and removes one
  a sender made up, so a request with another login, or none, is refused.
- It takes three requests: save a copy, list the copies, read one. There is no
  request that deletes.
- It accepts only the names described below, so a name can't reach outside the
  folder, and nothing over 50 MB. It stops with 1 GB left on the disk.
- It writes a copy under a temporary name and checks that it's a whole BHealthy
  database. Then it gives it its real name and answers with the SHA-256 of the file
  on the disk.
- A name that's taken is never written over. The same file sent twice is fine; a
  different one is refused.

It starts when you sign in to the computer. After a restart, copies wait on the phone
until then.

**Every copy stays.** A log with three workouts a week and a daily weigh-in measured
0.8 MB after a year, so the first year's copies, about 500, come to some 0.2 GB. You
can delete old ones by hand.

## Setting it up on the phone

The Backup card on the You tab gains a row, **Automatic backups**, reading "Off" or
"Last copy today, 14 sessions". It opens a sheet with one line, "A copy on your
computer after every workout", and one field for the address. If automatic updates
are on, the field already holds the same computer's `/backups/`.

- **Turn on** first looks at the copies already there. If one holds more sessions than
  the phone, it's offered before anything is sent; see "Getting it back".
- Then it sends the first copy at once, so a mistyped address or a computer that isn't
  ready says so there and then. The address is saved only after that copy arrives.
- Only `https` addresses are accepted.
- When it's on, the sheet also has **Back up now** and **Turn off**. Turning it off
  forgets the address and leaves the copies on the computer.

## When a copy is sent

A copy is **due** when either is true:

- a finished session, a weigh-in, [a run](walk-run.md) or [a routine](home-routine.md)
  was saved after the last copy that arrived;
- the phone holds more finished sessions than that copy did.

The second catches a session left open. It's finished the next day at the time of its
last set, which can be earlier than a copy a weigh-in made that evening.

The app looks when a session is finished, when a weigh-in or a run is saved, and when it
opens or comes back to the front. So a copy that couldn't go is caught the next time, and
a crash between Finish and the copy costs nothing.

One copy is sent at a time, off the main thread, and it gives up after 30 seconds. The
app asks iOS for a few more seconds if you lock the phone right after Finish. Plans,
settings and fixes to past sessions don't make a copy due; they go with the next one.

## What is sent

The same file **Export backup** makes, so Restore, Python and pandas read it as they do
today. Its name holds the day, the time and the finished sessions in it:
`BHealthy-auto-2027-01-05-181502-42-sessions.sqlite`.

1. The copy is made in the app's own temporary folder, and SQLite checks it.
2. It's sent, and the computer checks it again and saves it.
3. The app compares the computer's SHA-256 with its own. Only a match counts.
4. The phone's copy is deleted.

## Getting it back

After a reinstall the app is empty. Beside **Import your plan** and **Try the sample
plan**, on Home, Today and You, there is a third choice, **Restore a backup**. It opens
the same sheet, worded for it: **Look for it** takes the place of **Turn on**.

- Give the address, and the app offers the copy with the most sessions, and the newest
  of those when several are equal. **Bring it back** opens the review that exists today,
  with the backup beside what's on the phone, and the hold to confirm.
- Restoring also turns automatic backups on. One address does both. If the first copy
  after it doesn't arrive, the log is back but backups stay off, and the sheet says so.
- **Not now** turns backups on without restoring. Every copy stays on the computer.
- With no workouts there to bring back, backups turn on and the sheet says so.
- **Restore from backup** still opens any single file, including an older copy brought
  over by hand.

## When a copy can't go

| What happened | What the app does | What the sheet says |
| --- | --- | --- |
| The copy arrived | Notes the time and count | "Last copy today, 14 sessions" |
| No answer: the computer is off, or the phone is off the private network | Tries again next time | "Your computer didn't answer" |
| The computer doesn't know you | The same | "Your computer turned the copy away" |
| No room on the computer | The same | "Your computer is out of room" |
| The copy failed a check, or anything else | The same | "The copy didn't save" |
| Turning on: something answers, but it isn't the program that keeps copies | Stays off | "There's no place for copies at that address" |

Today says it one way, whatever the reason. While a finished workout is waiting after a
try that failed, a finished day adds "This workout is only on your phone · Try again". The
line goes by itself once the copy arrives, and never shows during a session.

**The weekly reminder stays as it is.** A copy that arrives has left the phone, so it
counts as a backup, like an export. While copies arrive you never see "Last backup 9
days ago". If none has for more than 7 days, the reminder takes the place of the line
above, and its **Back up now** exports by hand.

## Safety

- **The app now sends something.** Until this slice it only read a plan. It sends
  nothing until you turn this on, only to that one address, and it follows no redirect
  to another host.
- A copy holds workouts, body weight, and your plan with its notes. It isn't encrypted,
  like the ones you export. It's encrypted on the way, but anyone who can sign in to
  the computer can open it.
- The address must never be opened to the internet. If it were, by Tailscale Funnel,
  those requests carry no login and are refused.
- **Before Health data or photos enter the database,** copies must be encrypted or
  switched off. That slice can't ship without settling it.

## Data

No migration. The address, the time and count of the last copy, and the last problem
are kept in the app's preferences, not in the database. They belong to this install: a
restore replaces the whole database, and must not switch backups off. A copy that
arrives also sets `last_backup_at`, as an export does.

## Where the code goes

- **`CoreEngine`:** pure functions for whether a copy is due, a copy's name, reading a
  name back, and which copy to offer.
- **`Persistence`:** the time of the newest finished session, weigh-in, run or routine and
  the count of sessions, in one query, and a check that a finished copy is whole.
  `exportBackup` and `recordBackup` are reused.
- **The app:** sending, listing and reading copies (`URLSession`), the sheet, the third
  choice and the line on Today. No new dependency.
- **`tools/`:** `receive_backups.py` and its tests.

## Build order

1. **The computer's side first,** tried through Tailscale Serve. Its guide leaves two
   things open. Tried on December 22: Serve takes `/backups` off the path before the
   program sees it, and a 48 MB copy arrives whole in 0.2 seconds.
2. **The phone reaches the computer.** The plan updates use the same connection, so one
   plan read on the iPhone, at home and on cellular, shows it works.
3. The engine's rules and the storage, with their tests.
4. The app: sending, then the sheet, the restore and the line on Today.

## Not in this slice

- Copies while the app is closed. iOS can finish an upload for a closed app, but the
  app would have to wake up for the answer. It's worth adding if copies often wait.
- Encrypted copies.
- Removing old copies by itself.
- A second copy in a folder on the iPhone.

## Done when

- Engine tests cover: a copy due after a session, after a weigh-in, after a failure and
  after a session finished late; names that aren't copies; and the fullest copy
  offered, or none when the phone holds as much.
- Storage tests cover a copy made while a session is open, and one that fails its
  check.
- The receiver's tests cover: another login and none; a name that tries to leave the
  folder; a file that isn't BHealthy's, is cut short or is too big; a taken name; and a
  failure that leaves no partial file.
- On the iPhone:
  - finishing a workout on cellular and locking the phone at once still leaves a copy
    on the computer;
  - with the private network off, Finish is as fast as before, the line shows, and the
    copy goes once the network is back;
  - the app is deleted and installed again, and giving the address brings everything
    back with nothing missing.

## How this was chosen

**The computer, not a folder on the iPhone.** The first version of this spec put the
copies in a folder outside the app. That works with no connection, but it doesn't
survive a lost phone, and Apple doesn't say whether the files outlive the app. A
simulator suggested they do; it was never tried on an iPhone. The cost of the computer
is that it must be on and the phone connected, so a copy can wait until the app is next
opened.

**Not both.** Two places mean two sheets, two kinds of failure and two dates to
explain. The folder can still come later.

**Not a cloud service.** iCloud Drive or a server would work with the computer off, but
the log holds body weight and plan notes, and personal health information stays out of
iCloud in this project.

**Our own small program.** Tailscale can send files between devices, but from the share
sheet, with taps every time. A shared Windows folder would put the computer's password
on the phone.

**After the workout, not on a timer.** iOS decides when work runs in a closed app. The
end of a workout is when there's something new to lose.

**Every copy, not the last ten.** Room is short on a phone, not on a computer. With
nothing ever deleted, no mistake in the app can cost a copy.

**The time in the name.** Delete the app after one workout, log another the same day,
and two different logs have the same day and count. The time keeps them apart.

**The session count in the name.** The app can find the fullest copy without opening
every file, and so can you.

[Decision record 5](../adr/0005-backups-to-your-own-computer.md) keeps the short
version.
