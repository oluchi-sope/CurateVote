;; title: CurateVote
;; version: 1.0.0
;; summary: Decentralized music curation for community-driven playlist governance
;; description: A smart contract enabling community voting on playlist curation,
;;              shared listening experiences, and on-chain royalty aggregation for artists.

;; ========================================
;; CONSTANTS
;; ========================================

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_PLAYLIST_NOT_FOUND (err u101))
(define-constant ERR_TRACK_NOT_FOUND (err u102))
(define-constant ERR_ALREADY_VOTED (err u103))
(define-constant ERR_INVALID_PLAYLIST (err u104))
(define-constant ERR_INVALID_TRACK (err u105))
(define-constant ERR_INSUFFICIENT_FUNDS (err u106))
(define-constant ERR_VOTING_CLOSED (err u107))
(define-constant ERR_VOTING_ACTIVE (err u108))
(define-constant ERR_TRACK_ALREADY_EXISTS (err u109))
(define-constant ERR_NOT_CURATOR (err u110))
(define-constant ERR_ZERO_AMOUNT (err u111))
(define-constant ERR_INVALID_ARTIST (err u112))
(define-constant ERR_NO_ROYALTIES (err u113))

;; Voting thresholds
(define-constant VOTE_DURATION u1008) ;; ~7 days in blocks (assuming 10-min blocks)
(define-constant MIN_VOTES_REQUIRED u3)
(define-constant ROYALTY_PERCENTAGE u10) ;; 10% of contributions go to royalty pool

;; ========================================
;; DATA VARIABLES
;; ========================================

;; Counter for unique playlist IDs
(define-data-var playlist-counter uint u0)

;; Counter for unique track IDs
(define-data-var track-counter uint u0)

;; Total royalty pool
(define-data-var total-royalty-pool uint u0)

;; ========================================
;; DATA MAPS
;; ========================================

;; Playlist storage
(define-map playlists
    uint
    {
        name: (string-ascii 64),
        creator: principal,
        created-at: uint,
        track-count: uint,
        total-votes: uint,
        is-active: bool
    }
)

;; Track storage
(define-map tracks
    uint
    {
        playlist-id: uint,
        title: (string-ascii 128),
        artist: principal,
        artist-name: (string-ascii 64),
        uri: (string-ascii 256),
        upvotes: uint,
        downvotes: uint,
        added-by: principal,
        added-at: uint,
        voting-ends: uint,
        is-approved: bool
    }
)

;; Tracks within a playlist (playlist-id -> track-index -> track-id)
(define-map playlist-tracks
    { playlist-id: uint, index: uint }
    uint
)

;; User votes on tracks
(define-map user-votes
    { user: principal, track-id: uint }
    { vote-type: bool } ;; true = upvote, false = downvote
)

;; Curator permissions per playlist
(define-map curators
    { playlist-id: uint, curator: principal }
    bool
)

;; Artist royalty balances
(define-map artist-royalties
    principal
    uint
)

;; User contributions (for tracking listener support)
(define-map user-contributions
    principal
    uint
)

;; ========================================
;; PRIVATE FUNCTIONS
;; ========================================

;; Check if user is playlist creator or curator
(define-private (is-curator-or-creator (playlist-id uint) (user principal))
    (let (
        (playlist (map-get? playlists playlist-id))
    )
        (match playlist
            p (or
                (is-eq (get creator p) user)
                (default-to false (map-get? curators { playlist-id: playlist-id, curator: user }))
            )
            false
        )
    )
)

;; Calculate royalty amount
(define-private (calculate-royalty (amount uint))
    (/ (* amount ROYALTY_PERCENTAGE) u100)
)

;; ========================================
;; PUBLIC FUNCTIONS
;; ========================================

;; Create a new playlist
(define-public (create-playlist (name (string-ascii 64)))
    (let (
        (new-id (+ (var-get playlist-counter) u1))
    )
        (map-set playlists new-id {
            name: name,
            creator: tx-sender,
            created-at: stacks-block-height,
            track-count: u0,
            total-votes: u0,
            is-active: true
        })
        (map-set curators { playlist-id: new-id, curator: tx-sender } true)
        (var-set playlist-counter new-id)
        (ok new-id)
    )
)

;; Add a track to a playlist (starts voting period)
(define-public (add-track
    (playlist-id uint)
    (title (string-ascii 128))
    (artist principal)
    (artist-name (string-ascii 64))
    (uri (string-ascii 256))
)
    (let (
        (playlist (unwrap! (map-get? playlists playlist-id) ERR_PLAYLIST_NOT_FOUND))
        (new-track-id (+ (var-get track-counter) u1))
        (current-track-count (get track-count playlist))
    )
        ;; Check playlist is active
        (asserts! (get is-active playlist) ERR_INVALID_PLAYLIST)

        ;; Create the track
        (map-set tracks new-track-id {
            playlist-id: playlist-id,
            title: title,
            artist: artist,
            artist-name: artist-name,
            uri: uri,
            upvotes: u0,
            downvotes: u0,
            added-by: tx-sender,
            added-at: stacks-block-height,
            voting-ends: (+ stacks-block-height VOTE_DURATION),
            is-approved: false
        })

        ;; Add to playlist tracks
        (map-set playlist-tracks
            { playlist-id: playlist-id, index: current-track-count }
            new-track-id
        )

        ;; Update playlist
        (map-set playlists playlist-id
            (merge playlist { track-count: (+ current-track-count u1) })
        )

        (var-set track-counter new-track-id)
        (ok new-track-id)
    )
)

;; Vote on a track (upvote = true, downvote = false)
(define-public (vote-on-track (track-id uint) (upvote bool))
    (let (
        (track (unwrap! (map-get? tracks track-id) ERR_TRACK_NOT_FOUND))
        (playlist (unwrap! (map-get? playlists (get playlist-id track)) ERR_PLAYLIST_NOT_FOUND))
        (existing-vote (map-get? user-votes { user: tx-sender, track-id: track-id }))
    )
        ;; Check voting is still open
        (asserts! (<= stacks-block-height (get voting-ends track)) ERR_VOTING_CLOSED)

        ;; Check user hasn't already voted
        (asserts! (is-none existing-vote) ERR_ALREADY_VOTED)

        ;; Record the vote
        (map-set user-votes
            { user: tx-sender, track-id: track-id }
            { vote-type: upvote }
        )

        ;; Update track votes
        (if upvote
            (map-set tracks track-id
                (merge track { upvotes: (+ (get upvotes track) u1) })
            )
            (map-set tracks track-id
                (merge track { downvotes: (+ (get downvotes track) u1) })
            )
        )

        ;; Update playlist total votes
        (map-set playlists (get playlist-id track)
            (merge playlist { total-votes: (+ (get total-votes playlist) u1) })
        )

        (ok true)
    )
)

;; Finalize voting on a track (anyone can call after voting ends)
(define-public (finalize-track-voting (track-id uint))
    (let (
        (track (unwrap! (map-get? tracks track-id) ERR_TRACK_NOT_FOUND))
        (total-votes (+ (get upvotes track) (get downvotes track)))
    )
        ;; Check voting period has ended
        (asserts! (> stacks-block-height (get voting-ends track)) ERR_VOTING_ACTIVE)

        ;; Determine if track is approved
        (let (
            (is-approved (and
                (>= total-votes MIN_VOTES_REQUIRED)
                (> (get upvotes track) (get downvotes track))
            ))
        )
            (map-set tracks track-id
                (merge track { is-approved: is-approved })
            )
            (ok is-approved)
        )
    )
)

;; Contribute STX to support artists (royalty aggregation)
(define-public (contribute-to-royalties (amount uint))
    (let (
        (royalty-amount (calculate-royalty amount))
        (current-contributions (default-to u0 (map-get? user-contributions tx-sender)))
    )
        ;; Validate amount
        (asserts! (> amount u0) ERR_ZERO_AMOUNT)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update royalty pool
        (var-set total-royalty-pool (+ (var-get total-royalty-pool) royalty-amount))

        ;; Track user contribution
        (map-set user-contributions tx-sender (+ current-contributions amount))

        (ok royalty-amount)
    )
)

;; Distribute royalties to an artist (curator or owner function)
(define-public (distribute-royalties (artist principal) (amount uint))
    (let (
        (current-pool (var-get total-royalty-pool))
        (current-artist-royalties (default-to u0 (map-get? artist-royalties artist)))
    )
        ;; Only contract owner can distribute
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)

        ;; Check sufficient funds in pool
        (asserts! (<= amount current-pool) ERR_INSUFFICIENT_FUNDS)

        ;; Validate amount
        (asserts! (> amount u0) ERR_ZERO_AMOUNT)

        ;; Update royalty balances
        (var-set total-royalty-pool (- current-pool amount))
        (map-set artist-royalties artist (+ current-artist-royalties amount))

        (ok true)
    )
)

;; Artist claims their royalties
(define-public (claim-royalties)
    (let (
        (claimable (default-to u0 (map-get? artist-royalties tx-sender)))
    )
        ;; Check there are royalties to claim
        (asserts! (> claimable u0) ERR_NO_ROYALTIES)

        ;; Reset artist royalties
        (map-set artist-royalties tx-sender u0)

        ;; Transfer STX to artist
        (try! (as-contract (stx-transfer? claimable tx-sender (unwrap-panic (element-at? (list tx-sender) u0)))))

        (ok claimable)
    )
)

;; Add a curator to a playlist
(define-public (add-curator (playlist-id uint) (new-curator principal))
    (let (
        (playlist (unwrap! (map-get? playlists playlist-id) ERR_PLAYLIST_NOT_FOUND))
    )
        ;; Only creator can add curators
        (asserts! (is-eq (get creator playlist) tx-sender) ERR_NOT_AUTHORIZED)

        (map-set curators { playlist-id: playlist-id, curator: new-curator } true)
        (ok true)
    )
)

;; Remove a curator from a playlist
(define-public (remove-curator (playlist-id uint) (curator principal))
    (let (
        (playlist (unwrap! (map-get? playlists playlist-id) ERR_PLAYLIST_NOT_FOUND))
    )
        ;; Only creator can remove curators
        (asserts! (is-eq (get creator playlist) tx-sender) ERR_NOT_AUTHORIZED)

        ;; Cannot remove the creator
        (asserts! (not (is-eq (get creator playlist) curator)) ERR_NOT_AUTHORIZED)

        (map-delete curators { playlist-id: playlist-id, curator: curator })
        (ok true)
    )
)

;; Deactivate a playlist (creator only)
(define-public (deactivate-playlist (playlist-id uint))
    (let (
        (playlist (unwrap! (map-get? playlists playlist-id) ERR_PLAYLIST_NOT_FOUND))
    )
        (asserts! (is-eq (get creator playlist) tx-sender) ERR_NOT_AUTHORIZED)

        (map-set playlists playlist-id
            (merge playlist { is-active: false })
        )
        (ok true)
    )
)

;; Reactivate a playlist (creator only)
(define-public (reactivate-playlist (playlist-id uint))
    (let (
        (playlist (unwrap! (map-get? playlists playlist-id) ERR_PLAYLIST_NOT_FOUND))
    )
        (asserts! (is-eq (get creator playlist) tx-sender) ERR_NOT_AUTHORIZED)

        (map-set playlists playlist-id
            (merge playlist { is-active: true })
        )
        (ok true)
    )
)

;; ========================================
;; READ-ONLY FUNCTIONS
;; ========================================

;; Get playlist details
(define-read-only (get-playlist (playlist-id uint))
    (map-get? playlists playlist-id)
)

;; Get track details
(define-read-only (get-track (track-id uint))
    (map-get? tracks track-id)
)

;; Get track ID at playlist index
(define-read-only (get-playlist-track (playlist-id uint) (index uint))
    (map-get? playlist-tracks { playlist-id: playlist-id, index: index })
)

;; Check if user has voted on a track
(define-read-only (get-user-vote (user principal) (track-id uint))
    (map-get? user-votes { user: user, track-id: track-id })
)

;; Check if user is a curator
(define-read-only (is-curator (playlist-id uint) (user principal))
    (default-to false (map-get? curators { playlist-id: playlist-id, curator: user }))
)

;; Get artist royalty balance
(define-read-only (get-artist-royalties (artist principal))
    (default-to u0 (map-get? artist-royalties artist))
)

;; Get total royalty pool
(define-read-only (get-total-royalty-pool)
    (var-get total-royalty-pool)
)

;; Get user contribution total
(define-read-only (get-user-contributions (user principal))
    (default-to u0 (map-get? user-contributions user))
)

;; Get current playlist count
(define-read-only (get-playlist-count)
    (var-get playlist-counter)
)

;; Get current track count
(define-read-only (get-track-count)
    (var-get track-counter)
)

;; Check if track voting is still active
(define-read-only (is-voting-active (track-id uint))
    (match (map-get? tracks track-id)
        track (<= stacks-block-height (get voting-ends track))
        false
    )
)

;; Get track vote counts
(define-read-only (get-track-votes (track-id uint))
    (match (map-get? tracks track-id)
        track (ok {
            upvotes: (get upvotes track),
            downvotes: (get downvotes track),
            total: (+ (get upvotes track) (get downvotes track))
        })
        ERR_TRACK_NOT_FOUND
    )
)

;; Check if track is approved
(define-read-only (is-track-approved (track-id uint))
    (match (map-get? tracks track-id)
        track (get is-approved track)
        false
    )
)
