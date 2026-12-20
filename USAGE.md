# Using Ferrylane

Everything below is reachable in the running app. Sign in as
`cenius@cenius.ai` / `cenius` for the full admin experience, or as
`mara.olsson@example.com` / `commuter-mara` for the commuter view.

## 1. Operations dashboard (`/dashboard`)

The shift view for harbour operations, linked from the header on every screen:

- today's totals: crossings, still to sail, seats taken out of the day's total
  passenger spaces, average load (with its state in words) and how many commuter
  subscriptions are in place;
- **Load by harbour** — the load carried by each harbour today as a bar, with
  its crossing count, what is still to sail and its next departure;
- **Departures by hour** — the shape of the day, every crossing counted in its
  harbour's local time;
- **Next crossings across the network** — the next twelve departures from any
  harbour, soonest first, each linking to its crossing page and board;
- **Dispatch board** — the delay notices currently in force.

Leave it open while you change a crossing or publish a notice as an admin: the
figures move without a reload.

## 2. The network overview (`/`)

The front door: today's totals across the network (crossings, still to sail,
passengers aboard, active notices), a card per harbour with its next three
crossings and their capacity bars, and the latest delay notices. It refreshes
live — leave it open in a second tab while you change something as an admin.

## 3. A harbour board (`/h/HRB`)

Pick a harbour from the switcher, or open one from the overview.

- **Next departures** — the next five crossings, soonest first.
- **Later today** — the rest of the harbour's local day.
- **Departed earlier today** — kept for reference.
- Each row shows the local time, destination, vessel and operator, a status chip
  (`◆ Scheduled`, `▶ Boarding`, `✓ Departed`, `✕ Cancelled`) and the capacity
  bar: seats taken out of the vessel's capacity, the spaces left, and a load
  state in words ("Plenty of space", "Filling up", "Near full", "Full").
- A **delay notice banner** for the harbour sits above the departures, coloured
  by severity and naming the affected crossing when one is set.
- Click a departure time to open the **crossing detail** (`/h/HRB/crossings/12`):
  vessel, operator, capacity breakdown, local departure/arrival, crossing time
  and every notice that touches it.
- An unknown harbour code (`/h/ZZZ`) or a removed crossing shows a friendly
  panel that links back to a live board — never an error page.
- Times are shown in the harbour's own local time; the offset is printed on the
  board.

## 4. Accounts

`/register` creates a commuter account (email, username, password plus
confirmation) with per-field validation. `/sign-in` accepts either the email or
the username, has a show/hide password toggle, one non-enumerating
wrong-credential message, and disables the submit button while the attempt is in
flight. The header shows who is signed in and offers Sign out.

Reaching an admin route as a commuter redirects to the network overview with a
flash — the gate is server-side, not a hidden menu item.

## 5. Subscriptions (`/subscriptions`)

Every harbour is listed with its region, description and current state.
**Subscribe** / **Unsubscribe** toggles the state, which is stored against your
account: sign out and back in and it is still there. The header on every screen
shows how many harbours you follow, and the alerts badge shows unread notices.

## 6. Alerts inbox (`/alerts`)

Unread notices sit above read ones. Each item carries the severity, headline,
body, the harbour, when it arrived and an **Email copy** section with the exact
stored subject and plain-text body of the notice email. **Mark as read** clears
it from the unread badge (and the unread count in the header goes down).

With this page open, publish a notice for a harbour you follow as an admin: it
arrives in the inbox within a second as a toast, with no reload.

If you follow nothing you get an invitation to `/subscriptions`; if you follow a
harbour that has no notices yet, the empty state says so and links to its board.

## 7. Harbour operations — timetable (`/admin/sailings`)

- Filter the list by harbour and day; each row shows departure, arrival,
  destination, vessel, status and capacity, with a link to the public board.
- **New crossing** (`/admin/sailings/new`) opens a form pre-filled with a
  sensible slot: pick the harbour, vessel, times, status and seats taken, and
  type the destination. Blank destinations, an arrival before the departure and
  seats above the vessel's capacity are all rejected inline, and nothing is
  saved.
- Saving broadcasts on the harbour's topic, so any open public board already
  shows the new crossing.
- **Edit** changes any of those fields; a crossing that has already departed
  cannot be reopened.
- **Delete** asks for confirmation first, then removes the row from the admin
  list and every board.

## 8. Harbour operations — delay notices (`/admin/notices`)

- Notices are separated into **Published** and **Drafts**, each with a severity
  chip, the affected harbour (and crossing when set), and — for published
  notices — how many alerts were sent.
- **Compose notice** (`/admin/notices/new`) takes a harbour, an optional
  affected crossing, a severity, a headline (up to 140 characters) and a
  message. A blank headline, one over the limit or a message that is too short
  come back as inline errors.
- **Save draft** keeps it internal. **Save and publish**, or **Publish** from
  the list, fans out exactly one alert and one email copy per subscriber; the
  flash tells you how many commuters were alerted. Publishing twice never
  duplicates a delivery.
- **Unpublish** withdraws the notice: the banner leaves the harbour board while
  commuters keep the copy already delivered. **Delete** (behind a confirmation)
  removes the notice from the list, the board and every commuter inbox.

## 9. Live behaviour worth watching

1. Open a harbour board in one tab and `/admin/sailings` in another.
2. Change a crossing's status to **Boarding** and save. The open board updates
   in place — no reload.
3. Open `/alerts` as a subscriber of that harbour in a third tab and publish a
   notice for it. The alert toast appears immediately and the unread badge in
   the header increases.
4. Leave a board open: crossings move from **Next departures** to
   **Departed earlier today** on their own as the shared clock ticks.
