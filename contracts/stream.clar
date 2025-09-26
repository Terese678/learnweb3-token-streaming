;; title: stream

;; version: 3.0

;; summary: this smart contract creates a payment system where 
;; one can lock up some STX tokens and have them automatically flow to someone else over time.
;; it's like setting up an automatic salary payment system, or a subscription payment system

;; description: an automated automated system that one can deposit up front and the money 
;; is released in small amounts over time

;; author: Based on LearnWeb3, enhanced by Timothy Terse Chimbiv for Stacks Ascent program

;;----------------------------------
;; ERROR MESSAGES
;;----------------------------------

;; if someone tries to withdraw money from a stream where they're not the recipient
;; they will get this error 
(define-constant ERR_UNAUTHORIZED (err u0)) 

;; when someone tries to update details of a stream but provide an invalid signature for the consenting party
;; the invalid signature error will be thrown
(define-constant ERR_INVALID_SIGNATURE (err u1))                                             

;; if the stream creator tries to withdraw tokens not yet withdrawn by the recipient 
;; before the final block has been hit, they will get the stream still active error
(define-constant ERR_STREAM_STILL_ACTIVE (err u2))

;; when someone provids a stream-id that's not valid they get this errror
(define-constant ERR_INVALID_STREAM_ID (err u3))

;;----------------------------------
;; STORAGE VARIABLES
;;----------------------------------

;; this will keep track of how many payment streams that's been created so far
;; the counter initialized at u0 will go from 0, 1, 2, 3 etc each time someone creates a new stream
(define-data-var latest-stream-id uint u0)

;; this counter keeps the numbers changing 
(define-data-var nonce uint u0)

;;----------------------------------
;; THE MAIN STORAGE DATA MAPS
;;----------------------------------

;; this where we store information about each stream
(define-map streams uint {
    sender: principal,          ;; address of who's sending the money
    recipient: principal,       ;; the address of who's recieving it
    balance: uint,              ;; total money locked up for this stream 
    withdrawn-balance: uint,    ;; shows how much already taken out
    payment-per-block: uint,    ;; this is how much money to pay per block like hourly wage, but per block
    timeframe: (tuple (start-block uint) (stop-block uint)) ;; When this payment stream starts 
                                                            ;; and stops 
})

;;==================================
;; HELPER FUNCTIONS
;;==================================

;; CALCULATE-BLOCK-DELTA
;; @desc: this helper calculates how many blocks have passed
;; if any block has passed since the starting block of this stream
;; since the state will not be altered it can be a read-only function

;; NOTE: I'm using stacks-block-height instead of block-height 
;; this is the correct syntax for Clarity 3.0 the book uses old 2.5 syntax
;; stacks-block-height gives us the current block number on the Stacks blockchain

;; Create a new stream
(define-read-only (calculate-block-delta (timeframe (tuple (start-block uint) (stop-block uint))))
    (let
        (
            ;; extract when this payment subscription should begin
            (start-block (get start-block timeframe))

            ;; extract when this payment subscription should end
            (stop-block (get stop-block timeframe))

            ;; calculate how many blocks have passed
            (delta 
                ;; if the current block is before or equal to the stream start
                (if (<= stacks-block-height start-block)
                    ;; then: stream hasn't started yet, so 0 blocks active
                    u0
                    ;; else: stream has started, so check if it's still running
                    (if (< stacks-block-height stop-block)
                    ;; then: stream is still running, count blocks from start+1 to now
                        ;; then: stream is still running
                        (- stacks-block-height start-block)
                        ;; else: stream has ended, count total blocks from start+1 to end
                        (- stop-block start-block)
                    ) 
                )
            )
        )

        ;; return the number of active blocks
        delta
    )
)

;; BALANCE-OF
;; @desc: with this helper function we can fetch the withdrawable balance of either 
;; the stream sender or recipient
;; Check balance for a party involved in a stream
;; it takes in two parameters 
;; @param: 
;; - stream-id (payment stream to check)
;; - who (the wallet address of the person's balance we're checking)
(define-read-only (balance-of (stream-id uint) (who principal)) 
    (let
        (
            ;; look for the payment stream details, return 0 if stream does not exist
            (stream (unwrap! (map-get? streams stream-id) u0))

            ;; calculate how many blocks this stream has been running
            (block-delta (calculate-block-delta (get timeframe stream)))

            ;; calculate total money the recipient has earned so far
            (recipient-balance (* block-delta (get payment-per-block stream)))
        )

        ;; check who is asking for balance
        (if (is-eq who (get recipient stream))
            ;; if it is the recipient, show earned money minus what they already took out
            (- recipient-balance (get withdrawn-balance stream))
                ;; if it is not the recipient, check if it's the sender
                (if (is-eq who (get sender stream))
                    ;; if it is the sender: show leftover money they can get back
                    (- (get balance stream) recipient-balance)
                    ;; if it is neither sender nor recipient: they get nothing
                    u0
            )
        )
    )
)

;; HASH-STREAM
;; Get hash of stream
;; @desc: this hash-stream function creates a unique "receipt" saying 
;; the sender agrees to change Stream to pay a certain amount from block A to block B
;; this receipt can only be used once for these exact changes
;; preventing someone from reusing it maliciously
;; it takes in the following parameters
;; @params
;; - stream-id
;; - new-payment-per-block (the amount of money to pay each block might be new amount)
;; - new-time-frame-per-block (when the stream starts and stops might be new times)
(define-read-only (hash-stream 
    (stream-id uint) 
    (new-payment-per-block uint) 
    (new-timeframe (tuple (start-block uint) (stop-block uint))))
    (let 
        (
            ;; get the current stream information using its ID
            ;; if the stream does not exist just return a hash of zero
            (stream (unwrap! (map-get? streams stream-id) (sha256 0)))

            ;; here's a combination of stream information, new-payment, and new time frame
            (msg (concat (concat 
                (unwrap-panic (to-consensus-buff? stream)) 
                    (unwrap-panic (to-consensus-buff? new-payment-per-block))) 
                        (unwrap-panic (to-consensus-buff? new-timeframe)))
            )
        )

            ;; this turns combined information with a unique code that represents everything
            (sha256 msg)
    ) 
)

;; SIGNATURE VERIFICATION
;; this function checks if someone really signed a message
(define-read-only (validate-signature (hash (buff 32)) (signature (buff 65)) (signer principal)) 

    ;; check who signed the signature
    (is-eq 
        (principal-of? 
        ;; secp256k1-recover decodes message (hash) and the signature
      ;; We give it the original message (hash) and the signature
      ;; so if the signature is real, it tells us the public key of who signed it
      ;; but if the signature is fake, it returns false
            (unwrap! (secp256k1-recover? hash signature) false)) 

            ;; this puts our expected signer
            (ok signer)
    )
)

;;==================================
;; PUBLIC FUNCTIONS
;;==================================

;; CREATE A NEW STREAM
;; @desc: this function creates a new payment stream that automatically pays someone over time
;; to create this stream the creator must have some specifications which will be listed 
;; in our parameters
;; @params:
;; - recipient address: this is the wallet address that will receive the payments
;; - initial-balance: this is total amount of STX to lock up for this stream
;; - timeframe: this is when the stream starts and stops (start-block, stop-block)
;; - payment-per-block: how much STX to pay per block 
(define-public (stream-to (recipient principal) (initial-balance uint) (timeframe (tuple (start-block uint) (stop-block uint))) (payment-per-block uint))
    (let
        (
            ;; make a note of all stream informations
            (stream {
                sender: contract-caller,
                recipient: recipient,
                balance: initial-balance,
                withdrawn-balance: u0,
                payment-per-block: payment-per-block,
                timeframe: timeframe
            })

             ;; get the current stream nummber 
            (current-stream-id (var-get latest-stream-id))
        )

        ;; Transfer the money to the contract in an escrow so that 
        ;; the contract can pay it out automatiaclly
        ;; as contract will switch the tx-sender to the contract's pricipal 
        ;; the contract recieves the payment
        (try! (stx-transfer? initial-balance tx-sender (as-contract tx-sender)))

        ;; save the stream details
        (map-set streams current-stream-id stream)

        ;; Update our counter for the next stream by adding (u1)
        (var-set latest-stream-id (+ current-stream-id u1))

        ;; this will return the current stream id so we know which 
        ;; stream this is
        (ok current-stream-id)
    )
)

;; REFUEL
;; Increase the locked STX balance for a stream
;; @desc: this is like adding money to an existing payment plan
;; the function takes in the following parameters
;; @params:
;; - stream-id: which payment stream you want to add money to
;; - amount: the amount of money added
(define-public (refuel (stream-id uint) (amount uint)) 
    (let
        (
            ;; used the book version for better error handling with (unwrap!)
            ;; and more efficient map updates using merge function
            ;; from my clarity book I understand it's better to avoid (unwrap-panic)
            ;; so, retrieve the existing stream data and throw error if it does not exist
            (stream (unwrap! (map-get? streams stream-id) ERR_INVALID_STREAM_ID))
        )

        ;; check that the person adding money is the person who created this payment stream
        ;; only the original creator can add money to their stream
        ;; contract-caller = the person trying to add money right now
        ;; (get sender stream) = the person who originally created this payment stream
        ;; they both have to be the same people
        (asserts! (is-eq contract-caller (get sender stream)) ERR_UNAUTHORIZED)

        ;; Move the money from the creators wallet to contract's safe
        (try! (stx-transfer? amount contract-caller (as-contract tx-sender)))

        ;; Update the stream's records to show it now has more money
        ;; by taking the old stream info and just changing (merge) the total balance 
        (map-set streams stream-id 
            (merge stream {balance: (+ (get balance stream) amount)})
        )

        ;; confirm success shows how much money has been added
        (ok amount)
    )
)

;; WITHDRAW
;; @desc: this function enables recipients to withdraw earned money from a stream 
;; only the designated recipient can withdraw to prevent theft
;; withdraw recieved tokens
(define-public (withdraw (stream-id uint))
    (let
        (
            ;; find the stream using it's id number
            ;; if it does not exist then stop and throw error 
            (stream (unwrap! (map-get? streams stream-id) ERR_INVALID_STREAM_ID))

            ;; check how much money is available for the person to take out
            (balance (balance-of stream-id contract-caller))
        )

        ;; ensure that the person asking for money the same person who is supposed to receive it
        ;; this will prevent anyone else from stealing the recipient's earned money
        (asserts! (is-eq contract-caller (get recipient stream)) ERR_UNAUTHORIZED)

        ;; update our records to remember how much money this person has taken out
        ;; by adding the new amount to what they already took before
        (map-set streams stream-id 
            (merge stream {withdrawn-balance: (+ (get withdrawn-balance stream) balance)})
        )
        
        ;; send the money to the person who is withdrawing
        ;; if something goes wrong with sending, stop everything why we use try!
        (try! (as-contract (stx-transfer? balance tx-sender (get recipient stream))))

        ;; if everything worked then return the money they get
        (ok balance)
    )
)

;; REFUND
;; @desc: this function allows the sender to withdraw any pending STX token balance 
;; from the stream after the stream is no longer active
;; Withdraw excess locked tokens
(define-public (refund (stream-id uint))
    (let
        (
            ;; find the stream we want to refund money from
            (stream (unwrap! (map-get? streams stream-id) ERR_INVALID_STREAM_ID))

            ;; count how much allowance money wasn't spent yeT
            (balance (balance-of stream-id (get sender stream)))
        )

        ;; ensure that contract-caller is the stream sender
        (asserts! (is-eq contract-caller (get sender stream)) ERR_UNAUTHORIZED)

        ;; ensure the stream is past its stop-block 
        (asserts! (< (get stop-block (get timeframe stream)) stacks-block-height) ERR_STREAM_STILL_ACTIVE)

        ;; update our records by subtracting the leftover amount from the total stream balance
        (map-set streams stream-id (merge stream {
            balance: (- (get balance stream) balance),
        }))

        ;; send the leftover money back to the original sender
        (try! (as-contract (stx-transfer? balance tx-sender (get sender stream))))

        ;; return response with the amount of STX refunded
        (ok balance)
    )
)

;; UPDATING STREAM DETAILS
;; this function lets people change the payment amount and timeframe of an existing stream
;; but the BOTH people (sender and recipient) need to agree to these changes
;; Update stream configuration
;; UPDATING STREAM DETAILS
;; this function lets people change the payment amount and timeframe of an existing stream
;; but the BOTH people (sender and recipient) need to agree to these changes
;; Update stream configuration
(define-public (update-details
    (stream-id uint)
    (payment-per-block uint)
    (timeframe (tuple (start-block uint) (stop-block uint)))
    (signer principal)
    (signature (buff 65)))
    (let 
        (
            ;; find the stream we want to update
            (stream (unwrap! (map-get? streams stream-id) ERR_INVALID_STREAM_ID))  
        )

        ;; check the signature if it is from the right person by checking 
        ;; by hashing the new details and checking if the signature matches
        (asserts! (validate-signature (hash-stream stream-id payment-per-block timeframe) 
            signature signer) 
            ERR_INVALID_SIGNATURE
        )

        ;; checking two scenarios here: the sender of the stream and the recipient of the stream
        (asserts!
            (or
                ;; the sender wants to make changes, and the recipient agrees
                ;; - contract-caller is the person calling this function at the moment
                ;; - signer is the person who provided the signature who agreed to the changes
                (and (is-eq (get sender stream) contract-caller) (is-eq (get recipient stream) signer))

                ;; he recipient wants to make changes, and the sender agrees
                ;; hence we us is-eq to compare them making sure they both agree
                (and (is-eq (get sender stream) signer) (is-eq (get recipient stream) contract-caller))
            )
                ERR_UNAUTHORIZED
        )

        ;; we keep everything the same but we update payment-per-block and timeframe
        (map-set streams stream-id (merge stream {
            payment-per-block: payment-per-block,
            timeframe: timeframe
        }))

        ;; ok true if everything is successful
        (ok true)
    )
)

