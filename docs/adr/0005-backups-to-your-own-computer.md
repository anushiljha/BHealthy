# 5. Backups to your own computer

Proposed December 22, 2026. Merging this record accepts it. It replaces one line of
[decision record 3](0003-plan-updates-over-a-private-address.md): "The app only
reads."

## Context

Deleting the app erased a workout, and a backup made by hand is easy to forget. The
first plan was a copy in a folder on the iPhone, outside the app. It wouldn't survive a
lost phone, and whether it survives a deleted app was still to be proven. Meanwhile
the phone already reads its plan from a computer over a private network.

## Decision

- **The app sends a copy of the log to your own computer** after a workout or a
  weigh-in, over the private network the plan comes from. It's off until you turn it
  on.
- **A small program in `tools/` receives it.** It listens only on the computer itself,
  behind Tailscale Serve, and answers only your own login.
- **Nothing is ever deleted or replaced** by a request.
- **After a reinstall, the same address restores the log.**

## Alternatives

- **A folder on the iPhone:** needs no connection, but is lost with the phone.
- **Both:** two places to set up and explain, for a gap that closes when the app next
  opens.
- **iCloud Drive or a server:** works with the computer off, but personal health
  information stays out of iCloud here, and a server is one more thing to run.
- **Sending files with Tailscale itself:** needs taps every time.

## Consequences

- A copy arrives only when the computer is on and the phone is connected to the private
  network. Otherwise it waits until the app next opens, and Today says so.
- The app now sends personal data, though only to an address you typed.
- The computer holds unencrypted copies, so whoever can sign in to it can read them.
- The log is on the computer after every workout, ready for Python.

The details are in [the spec](../specs/automatic-backups.md).
