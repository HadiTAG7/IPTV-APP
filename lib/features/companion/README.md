# LAN companion and playback handoff

`CompanionScreen` is a home destination; `IptvApp` retains
`companionServiceProvider`. Nothing listens on the network until the user enables
the remote. The QR opens a self-contained Arabic/English phone page. It supports
subscription selection, channel lists, search, tune, play/pause, stop, channel
previous/next, volume, ten-second seeks, and moving user-created lists up/down.
List moves validate the complete previously observed order inside a transaction.

The QR uses a 256-bit random fragment token (never a query parameter). The browser
removes the fragment from history and keeps access in sessionStorage so refresh
works. Pairing expires after two hours and is revoked by Stop, account change,
backgrounding, or disposal. Browser mutations require the bearer, exact Origin,
and exact Host. Bodies, read time, in-flight work, handles, and replay storage
are bounded. Display fields use textContent; no third-party scripts are loaded.

## Player integration

Register one `CompanionPlaybackBinding` when the current player session is ready,
and call its returned unregister callback on exit/disposal. Supply getters for
the current request and engine position (not the original route arguments).

* `control` handles `CompanionControl` commands.
* `stop` cancels tune/reconnect work and **awaits actual engine stop/drains**.
  It may remove the player route, preserving the root send dialog above it.
* `play` tunes in the existing live session when possible. Otherwise it awaits
  the old stop, removes that route, and opens through normal `openPlayer` budget
  checks. It must not stack another active player.

Render `CompanionSendButton` in the player action bar. The service holds a launch
lock through registration of the target session, preventing rapid remote tunes
from stacking routes. A mount timeout fails closed until registration or Stop.

## Handoff

On the receiver, enable Phone remote. On the sender, paste the receiver's full
pairing link into Add receiver; no native camera scanner is required. Links are
kept in memory only. Both apps must be open on the same private IPv4 LAN, signed
in to the same app account with the source synced. Internet is needed to verify
account ownership. This is not casting to an arbitrary TV or WAN/cloud handoff.

Prepare/commit requests bind account UID, operation, bearer, timestamp, fresh
nonce, and canonical payload in an HMAC. Account proof uses a random private
Firebase envelope under existing owner rules; no deployment is needed. The
UID-scoped reserved record has `deleted=true`, so **old and new** generic sync
readers skip its JSON and never export its secret or copy it when switching
accounts. Dedicated proof reads use create-only or updateTime preconditions and
return only HMAC output. No Firebase token, subscription password, stream URL,
or raw URL-bearing catalog key is sent to a peer.

The receiver resolves the cloud source ID and hashed item key against its own
catalog and source adapter, then asks for acceptance. Live, movies and episodes
are supported; uncached episode details are resolved through the local source.
Catch-up handoff is explicitly unsupported. After acceptance, the sender captures
its final VOD position and awaits stop before sending a one-use commit. The
receiver opens through the registered binding/normal budget path. Failed or
uncertain delivery never restarts the sender automatically, because the receiver
may already have opened its stream.

HTTP on the trusted LAN is not encrypted; the UI states this. There is no automatic
device discovery or durable trust across application restarts. Search currently
returns up to 200 channel matches, paged in groups of 50. List moves are available
for at most 500 user lists; catalog identity lookup is bounded at one million
items. Local connection budgets are respected; unrelated streams on devices
outside this paired handoff remain outside the app's global visibility.

## Verification

The parent runs shared generation/analyze/tests. Relevant tests are under
`test/features/companion`: socket protocol authorization/origin/expiry/replay,
accept-stop-open order, catalog privacy and resume, authenticated list reordering,
route-mount locking, bilingual/manual pairing UI and lifecycle, and fake-only
account/private-envelope compatibility. `CompanionFakeCloud` intercepts every
request and has no network fallback. No test uses a real source or credential.
