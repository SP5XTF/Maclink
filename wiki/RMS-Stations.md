# RMS stations

The **RMS stations** tab lists Winlink gateways for the current profile's link
type and modem.

## The list

- Columns: callsign, locator, frequency (VFO/dial), mode, distance, bearing
  and **path quality** from VOACAP for the current hour.
- Filters: band, mode, callsign search. Sorting: distance, quality, callsign,
  frequency…
- **Map**: gateways around your locator (the map is centred on your QTH).
- **Refresh from winlink.org** downloads the list through Pat (internet).
- Without internet: **Request list by radio** puts a request to Winlink
  INQUIRY into the Outbox; the reply arrives with the next connection and is
  imported automatically. This service needs your own Winlink API key
  (Settings → Winlink account; keys are issued by the Winlink Development Team).

## Station menu (right click)

- **Connect**, **Connect via Winlink (CMS)**, **Connect radio-only (Hybrid)**
- **Set as default** — the station used by the toolbar *Radio* button for this
  profile
- **Add to / Remove from favourites**
- **Repeater and tone…** (FM profiles) — repeater shift, offset and CTCSS for
  this station; see [Radio profiles → FM channel](Radio-Profiles#fm-channel)

## Network

The switch above the list chooses **Winlink (CMS)** or **Radio-only (Hybrid)**
for connections; see [P2P and radio-only](P2P-and-Radio-only).

## Favourites and history

- **Favourites** — stations marked with a star. One click connects and
  switches to the station's radio profile. Favourites are also used by
  [scheduled connections](Scheduled-Connections).
- **Connection history** — every session with date, station, link, result,
  messages, bytes and time. **Reconnect** repeats a session; the star in the
  first column adds the station to favourites.
