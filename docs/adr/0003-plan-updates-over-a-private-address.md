# 3. Plan updates over a private address

Proposed December 21, 2026. Merging this record accepts it.

## Context

The plan changes often once it meets a real gym: machines are far apart, or
missing. Each change meant sending a file to the phone and importing it by hand.
Until now the app had no network code at all, and that's worth giving up only for
something small and one-way.

## Decision

- **The app reads the plan from one `https` address,** typed once on the You tab,
  each time it opens. It's off until then.
- **The address belongs to a private network** that only your own devices can
  reach, such as Tailscale Serve sharing a folder with one file in it.
- **The app only reads.** Nothing is sent, and there's no account. (Changed by
  [decision record 5](0005-backups-to-your-own-computer.md): backups are sent, once
  you turn them on.)
- **A valid new plan is used without asking,** unless it would split an exercise's
  history or drop the phase you're in.

## Alternatives

- **iCloud Drive:** works with the computer asleep, but plan notes can hold
  personal health information, which stays out of iCloud here.
- **A shared Windows folder through Files:** no network code, but access to a
  network folder isn't dependable between launches.
- **A private repo or gist:** needs a token on the phone, and puts a personal file
  on a public service.
- **Import by hand:** stays as the fallback.

## Consequences

- An update arrives only when the computer is on and the phone is connected to the
  private network. Otherwise the plan in use stays.
- The network code is one download through `URLSession`, with no new dependency.
- The certificate puts the computer's name on the private network in a public log.
  The file itself stays private.

The details are in [the spec](../specs/plan-updates.md).
