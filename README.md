# CurateVote

Decentralized music curation contract for community-driven playlist governance and shared listening experience voting with on-chain royalty aggregation.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions Documentation](#contract-functions-documentation)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

CurateVote is a Clarity smart contract built on the Stacks blockchain that enables decentralized playlist curation through community voting. The platform allows users to create playlists, submit tracks for community review, and participate in democratic voting to determine which tracks get approved. Additionally, the contract implements an on-chain royalty aggregation system that allows listeners to support artists directly.

## Features

### Playlist Management
- Create and manage community-driven playlists
- Assign multiple curators to help manage playlist content
- Activate and deactivate playlists as needed
- Track playlist statistics including total votes and track count

### Democratic Track Curation
- Submit tracks to playlists with associated artist information
- Time-limited voting periods (approximately 7 days per track)
- Upvote and downvote mechanism for community decisions
- Automatic track approval based on voting thresholds
- Minimum vote requirements to ensure community participation

### On-Chain Royalty System
- Contribute STX to support artists in the ecosystem
- Automatic royalty pool aggregation (10% of contributions)
- Contract owner distributes royalties to artists
- Artists can claim accumulated royalties directly

### Curator System
- Playlist creators automatically become curators
- Add or remove curators for collaborative playlist management
- Role-based access control for playlist operations

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Vote Duration | 1008 blocks (~7 days) |
| Minimum Votes Required | 3 |
| Royalty Percentage | 10% |

### Data Structures

**Playlist Storage:**
- Name (max 64 ASCII characters)
- Creator principal
- Creation block height
- Track count
- Total votes
- Active status

**Track Storage:**
- Associated playlist ID
- Title (max 128 ASCII characters)
- Artist principal and name
- URI (max 256 ASCII characters)
- Upvotes and downvotes count
- Submitter information
- Voting end block
- Approval status

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_NOT_AUTHORIZED | Caller lacks permission |
| u101 | ERR_PLAYLIST_NOT_FOUND | Playlist does not exist |
| u102 | ERR_TRACK_NOT_FOUND | Track does not exist |
| u103 | ERR_ALREADY_VOTED | User has already voted |
| u104 | ERR_INVALID_PLAYLIST | Playlist is inactive |
| u105 | ERR_INVALID_TRACK | Track is invalid |
| u106 | ERR_INSUFFICIENT_FUNDS | Not enough funds available |
| u107 | ERR_VOTING_CLOSED | Voting period has ended |
| u108 | ERR_VOTING_ACTIVE | Voting period is still active |
| u109 | ERR_TRACK_ALREADY_EXISTS | Track already exists |
| u110 | ERR_NOT_CURATOR | User is not a curator |
| u111 | ERR_ZERO_AMOUNT | Amount cannot be zero |
| u112 | ERR_INVALID_ARTIST | Invalid artist principal |
| u113 | ERR_NO_ROYALTIES | No royalties to claim |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/yourusername/CurateVote.git
cd CurateVote
```

2. Install dependencies:
```bash
cd CurateVote_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

Or using Vitest:
```bash
npm test
```

## Usage Examples

### Creating a Playlist

```clarity
;; Create a new playlist named "Summer Hits 2024"
(contract-call? .CurateVote create-playlist "Summer Hits 2024")
;; Returns: (ok u1) - the new playlist ID
```

### Adding a Track

```clarity
;; Add a track to playlist ID 1
(contract-call? .CurateVote add-track
    u1                                          ;; playlist-id
    "Awesome Song"                              ;; title
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 ;; artist principal
    "Artist Name"                               ;; artist-name
    "ipfs://QmXyz..."                          ;; uri
)
;; Returns: (ok u1) - the new track ID
```

### Voting on a Track

```clarity
;; Upvote track ID 1
(contract-call? .CurateVote vote-on-track u1 true)

;; Downvote track ID 1
(contract-call? .CurateVote vote-on-track u1 false)
```

### Finalizing Track Voting

```clarity
;; Finalize voting after the voting period ends
(contract-call? .CurateVote finalize-track-voting u1)
;; Returns: (ok true) if approved, (ok false) if rejected
```

### Contributing to Royalties

```clarity
;; Contribute 1000 microSTX to the royalty pool
(contract-call? .CurateVote contribute-to-royalties u1000000)
;; Returns: (ok u100000) - royalty amount added to pool (10%)
```

### Claiming Royalties (as an Artist)

```clarity
;; Claim accumulated royalties
(contract-call? .CurateVote claim-royalties)
;; Returns: (ok <amount>) - amount claimed
```

### Managing Curators

```clarity
;; Add a curator to playlist ID 1
(contract-call? .CurateVote add-curator u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Remove a curator from playlist ID 1
(contract-call? .CurateVote remove-curator u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## Contract Functions Documentation

### Public Functions

#### `create-playlist`
Creates a new playlist with the caller as creator and curator.

| Parameter | Type | Description |
|-----------|------|-------------|
| name | string-ascii 64 | Name of the playlist |

**Returns:** `(ok uint)` - The new playlist ID

---

#### `add-track`
Adds a track to a playlist and initiates the voting period.

| Parameter | Type | Description |
|-----------|------|-------------|
| playlist-id | uint | ID of the target playlist |
| title | string-ascii 128 | Track title |
| artist | principal | Artist's wallet address |
| artist-name | string-ascii 64 | Display name of the artist |
| uri | string-ascii 256 | URI pointing to track metadata/content |

**Returns:** `(ok uint)` - The new track ID

---

#### `vote-on-track`
Cast a vote on a track during its voting period.

| Parameter | Type | Description |
|-----------|------|-------------|
| track-id | uint | ID of the track |
| upvote | bool | true for upvote, false for downvote |

**Returns:** `(ok bool)`

---

#### `finalize-track-voting`
Finalizes voting on a track after the voting period ends. Can be called by anyone.

| Parameter | Type | Description |
|-----------|------|-------------|
| track-id | uint | ID of the track |

**Returns:** `(ok bool)` - Whether the track was approved

---

#### `contribute-to-royalties`
Contribute STX to support artists. 10% goes to the royalty pool.

| Parameter | Type | Description |
|-----------|------|-------------|
| amount | uint | Amount of microSTX to contribute |

**Returns:** `(ok uint)` - Royalty amount added to pool

---

#### `distribute-royalties`
Distribute royalties to an artist. Contract owner only.

| Parameter | Type | Description |
|-----------|------|-------------|
| artist | principal | Artist's wallet address |
| amount | uint | Amount to distribute |

**Returns:** `(ok bool)`

---

#### `claim-royalties`
Allows artists to claim their accumulated royalties.

**Returns:** `(ok uint)` - Amount claimed

---

#### `add-curator`
Add a curator to a playlist. Creator only.

| Parameter | Type | Description |
|-----------|------|-------------|
| playlist-id | uint | ID of the playlist |
| new-curator | principal | Curator's wallet address |

**Returns:** `(ok bool)`

---

#### `remove-curator`
Remove a curator from a playlist. Creator only.

| Parameter | Type | Description |
|-----------|------|-------------|
| playlist-id | uint | ID of the playlist |
| curator | principal | Curator's wallet address |

**Returns:** `(ok bool)`

---

#### `deactivate-playlist`
Deactivate a playlist. Creator only.

| Parameter | Type | Description |
|-----------|------|-------------|
| playlist-id | uint | ID of the playlist |

**Returns:** `(ok bool)`

---

#### `reactivate-playlist`
Reactivate a playlist. Creator only.

| Parameter | Type | Description |
|-----------|------|-------------|
| playlist-id | uint | ID of the playlist |

**Returns:** `(ok bool)`

---

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-playlist` | playlist-id: uint | optional tuple | Get playlist details |
| `get-track` | track-id: uint | optional tuple | Get track details |
| `get-playlist-track` | playlist-id: uint, index: uint | optional uint | Get track ID at playlist index |
| `get-user-vote` | user: principal, track-id: uint | optional tuple | Get user's vote on a track |
| `is-curator` | playlist-id: uint, user: principal | bool | Check if user is a curator |
| `get-artist-royalties` | artist: principal | uint | Get artist's claimable royalties |
| `get-total-royalty-pool` | none | uint | Get total royalty pool balance |
| `get-user-contributions` | user: principal | uint | Get user's total contributions |
| `get-playlist-count` | none | uint | Get total number of playlists |
| `get-track-count` | none | uint | Get total number of tracks |
| `is-voting-active` | track-id: uint | bool | Check if voting is still active |
| `get-track-votes` | track-id: uint | response tuple | Get vote counts for a track |
| `is-track-approved` | track-id: uint | bool | Check if track is approved |

## Deployment Guide

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or create a testnet configuration.

2. Ensure your wallet has testnet STX tokens from the [Stacks Testnet Faucet](https://explorer.stacks.co/sandbox/faucet?chain=testnet).

3. Deploy using Clarinet:
```bash
cd CurateVote_contract
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Create a mainnet deployment plan:
```bash
clarinet deployments generate --mainnet
```

2. Review the deployment plan in `deployments/` directory.

3. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

**Important:** Ensure you have sufficient STX for deployment fees and thoroughly test on testnet before mainnet deployment.

### Post-Deployment Verification

1. Verify the contract on the [Stacks Explorer](https://explorer.stacks.co/)
2. Test basic functionality with read-only calls
3. Create a test playlist to confirm write operations

## Security Notes

### Access Control
- Only the contract owner (deployer) can distribute royalties from the pool
- Only playlist creators can add/remove curators and deactivate playlists
- Curators cannot be removed if they are the playlist creator
- Each user can only vote once per track

### Voting Integrity
- Voting periods are enforced by block height
- Track approval requires both minimum votes and majority upvotes
- Votes cannot be changed once cast
- Voting cannot be finalized until the voting period ends

### Financial Security
- STX transfers use the built-in `stx-transfer?` function
- Royalty claims reset the artist's balance before transfer
- Zero-amount transactions are explicitly blocked
- Royalty distribution is capped by available pool balance

### Recommendations
- Always verify contract addresses before interacting
- Test all functionality on testnet before mainnet use
- Monitor royalty pool balances regularly
- Consider implementing multi-sig for royalty distribution in production

### Known Limitations
- Track URIs are stored on-chain; consider using IPFS or similar for large metadata
- Voting period is fixed at contract deployment
- No mechanism to modify tracks after submission
- Curators currently have limited special permissions beyond the creator

## License

This project is open source. See the LICENSE file for details.

---

Built on [Stacks](https://www.stacks.co/) | Powered by [Clarity](https://clarity-lang.org/)
