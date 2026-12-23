# Automatic backups

Finish a workout, and a copy of your log is saved to a folder on the iPhone that
isn't part of the app. If BHealthy is ever deleted, install it again, pick that
folder, and everything comes back.

Exporting by hand stays, for a copy that leaves the phone.

## What has to hold

1. Once the folder is picked, a backup needs no taps.
2. The copies are still there after the app is deleted.
3. Nothing the app does by itself removes the fullest copy. A fresh, empty install
   can't push out a year of training.
4. A copy that fails never blocks a workout, and you find out the same day.
5. No copy goes to iCloud Drive.

## Setting it up

The Backup card on the You tab gains a row, **Automatic backups**, reading "Off" or
"Last copy today, 14 sessions". It opens a sheet with one line, "A copy after every
workout, in a folder that stays if the app goes", and one button, **Choose a
folder**.

- The system's folder picker opens. The sheet suggests **On My iPhone**.
- Unless the folder is already BHealthy's, the app makes one inside it called
  `BHealthy backups`. A folder that belongs to another app would be deleted with
  that app, so the sheet says to stay out of those.
- A folder in iCloud Drive is turned down: "That folder is in iCloud, and your log
  stays out of it. Pick one under On My iPhone."
- The first copy is made at once, so a folder that doesn't work says so there and
  then.
- When it's on, the sheet also has **Back up now**, **Change folder** and **Turn
  off**. Turning it off keeps the copies.

## When a copy is made

A copy is **due** when a finished session or a weigh-in is newer than the last copy.
That is worked out from times the database already keeps, so nothing has to be
remembered, and a crash between Finish and the copy costs nothing.

The app looks:

- when a session is finished;
- when a weigh-in is saved;
- when the app opens or comes back to the front, which catches a copy that failed
  and a session left open on an earlier day.

One copy is made at a time, off the main thread. The app asks iOS for a few more
seconds if you lock the phone right after Finish. Plans, settings and fixes to past
sessions don't make a copy due; they go along with the next one.

## What is written

The same file **Export backup** makes, so Restore, Python and pandas read it as they
do today. Its name holds the day and the number of finished sessions:
`BHealthy-auto-2027-01-05-42-sessions.sqlite`.

1. The copy is made in the app's own temporary folder, and SQLite checks it.
2. It is written to the backup folder under a temporary name, then read back and
   compared.
3. It is renamed. A half-written file never carries a real name.
4. Only then are older copies removed.

**What stays:** one copy a day, the newest ten, and always the one with the most
sessions. The app removes only files that carry its own `BHealthy-auto` name, so a
backup you exported into the same folder is never touched. A year of three workouts
a week with a daily weigh-in measured 0.8 MB, so ten copies stay small.

## Getting it back

After a reinstall the app is empty. Beside **Import your plan** and **Try the sample
plan**, on Home, Today and You, there is a third choice, **Restore a backup**. It
opens the same sheet.

- **Choose a folder** looks for copies in the folder you pick, and in a
  `BHealthy backups` folder inside it.
- If one holds more sessions than the phone, the app offers it before making any
  copy of its own: the review that exists today, with the backup beside what's on
  the phone, and the hold to confirm. It offers the fullest copy, and the newest of
  those when several are equal.
- Restoring also leaves automatic backups on, with that folder. One pick does both.
- **Not now** turns backups on without restoring. The fullest copy stays, as above.
- **Restore from backup** still opens any single file, including an older copy.

## When something goes wrong

| What happened | What the app does | What you see |
| --- | --- | --- |
| The copy worked | Nothing more | The date and count on You; nothing on Today |
| The folder is gone, or iOS no longer allows it | Stops until a folder is picked | "Backups stopped: the folder is gone · Choose a folder" |
| No space left | Keeps the older copies; tries again next time | "No room for today's backup · Try again" |
| The copy failed its check, or anything else | Keeps the older copies; tries again next time | "Today's backup didn't save · Try again" |

The line shows on Today's done card, where you land after a workout, and on You. It
never shows during a session.

## The reminder

A copy in this folder survives losing the app, not losing the phone. Today's weekly
line keeps its job but relaxes:

| Automatic backups | Today's line appears | It reads |
| --- | --- | --- |
| Off | After 7 days without an export, as now | As now |
| On, and up to date | After 30 days without an export | "Last copy off this phone 31 days ago · Back up now" |
| On, but failing | At once | The line from the table above, in its place |

Before any export, the 30 days count from the first session, as the 7 do now, and
the line reads "No copy off this phone yet · Back up now".

"Last backup" on the You tab still means the last one that left the phone. The two
dates are never mixed.

## Safety

- The files aren't encrypted, like the ones you export. They hold workouts, body
  weight and your plan with its notes. Anyone holding the unlocked phone can open
  them, and so can an app you give that folder to.
- **Before Health data or photos enter the database,** automatic copies must be
  encrypted or switched off. That slice can't ship without settling it.
- The app reaches only the folder you picked, and nothing goes over the network.
- The iPhone's own backups may include the folder, as they may the app's database.

## Data

No migration. The folder's bookmark (the token iOS gives an app to reach a folder
again), the date and count of the last copy, and the last problem are kept in the
app's preferences, not in the database. They belong to this install: a restore
replaces the whole database, and must not switch backups off or point them at a
folder from another install.

A restored database says it was last exported when that copy was made, so after a
restore the 30 days start from there.

## Where the code goes

- **`CoreEngine`:** pure functions for whether a copy is due, a copy's name, reading a
  name back, which files to remove, and which to offer. `BackupReminder.due` learns
  whether automatic backups are working.
- **`Persistence`:** the time of the newest finished session or weigh-in, in one query,
  and a check that a finished copy is whole. `exportBackup` is reused.
- **The app:** the folder (picker, bookmark, coordinated reads and writes), the sheet,
  and the two new lines. No new dependency.

## Build order

1. **Prove the folder first,** with a bare debug screen, before any other code. Apple's
   guide to [folder access](https://developer.apple.com/documentation/uikit/providing-access-to-directories)
   lets an app save a bookmark to a picked folder and use it on the next launch, and
   warns that this can fail. It doesn't answer these, so they're tried in a simulator
   where possible and then on the iPhone:
   - the files are still there after BHealthy is deleted;
   - the bookmark still works after a restart, and after a new build is installed
     over the app;
   - a folder in iCloud Drive can be recognized;
   - On My iPhone itself can be picked, or the sheet has to ask for a folder inside it.

   If the files don't survive, this design is dropped, and the spec comes back with
   another place to put them.
2. The engine's rules and their tests.
3. The copy, then the sheet, the restore offer and the two lines.

## Not in this slice

- A copy that leaves the phone by itself, such as to a computer on the private
  network.
- Encrypted backups.
- Copies on a schedule while the app is closed.
- Choosing how many copies to keep.

## Done when

- Engine tests cover: a copy due after a session, after a weigh-in and after a failure;
  one copy a day; ten kept; the fullest kept when it's the oldest; an empty install
  beside a full folder; and files with other names left alone.
- Storage tests cover a copy made while a session is open, and one that fails its
  check.
- On the iPhone:
  - finishing a workout and locking the phone at once still leaves a copy;
  - the app is deleted and installed again, and picking the folder brings everything
    back with nothing missing;
  - deleting the folder shows the line, and picking a new one clears it.

## How this was chosen

**A folder you pick, not the app's own.** Files kept inside the app are deleted with
it, even when they show up in Files. The same goes for storage shared between one
developer's apps, once the last of them is gone. The keychain can outlast an app, but
it's made for passwords, and Apple doesn't promise it.

**Not iCloud Drive.** It would survive a lost phone too, but the log holds body weight
and plan notes, and personal health information stays out of iCloud in this project.

**Not the computer, yet.** Plan updates already read from one over a private network,
but sending a log there needs a program that accepts files, and a computer that's on
when the workout ends. It would make a good second copy later.

**After the workout, not on a timer.** iOS decides when work runs in a closed app. The
end of a workout is when there's something new to lose.

**Ten copies, not one.** If the log were damaged, or a session deleted by mistake, a
single copy would be overwritten with the damage the same day.

**The session count in the name.** The app can find the fullest copy without opening
every file, and so can you, in Files.

**Quiet when it works.** A "Backed up" line after every workout would soon go unread,
and so would the one that matters.
