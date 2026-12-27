; =========================================================================================
; Student Name:    Lorenzo Williams
; Course:          CSC2025X02 - Computer Architecture / Assembly Language Programming
; Program Title:   Final Exam Part 2 - Simplified Blackjack Game (Single-Deck Edition)
; Date:            December 4, 2026
;
; Functional Description:
;   This program implements an interactive, single-deck Blackjack game in 32-bit x86 MASM.
;   It displays game instructions, deals two random unique cards from a standard 52-card
;   deck to the player, dynamically optimizes Ace values (11 or 1) to prevent busting, and
;   allows the player to Hit or Stand until they stand, hit 21, or bust. Once the player
;   stands without busting, the house deals two unique cards and automatically hits while
;   its hand total is under 17. Finally, the program compares hand totals, declares the
;   winner (or tie), and prompts the user with a case-insensitive Play Again option.
;
; Inputs:
;   - Player menu choice to Hit ('H'/'h') or Stand ('S'/'s') via ReadChar.
;   - Player choice to play another round ('Y'/'y' or 'N'/'n') via ReadChar.
;
; Outputs:
;   - Formatted game instructions, card ranks and suits (e.g., "Ace of Spades"), current
;     hand totals, bust/win/loss/tie banners, and a closing farewell message via WriteString
;     and WriteDec.
;
; Memory Usage:
;   - deckUsed (52 BYTE array): Tracks whether each card (0..51) has been dealt (0 = free,
;     1 = dealt) to enforce single-deck rules and earn bonus functionality.
;   - cardsDealt (DWORD): Counts total cards dealt from the current deck to trigger reshuffle.
;   - playerHand (12 BYTE array) & playerCount (DWORD): Stores card IDs and count for player.
;   - houseHand (12 BYTE array) & houseCount (DWORD): Stores card IDs and count for house.
;   - String tables (suitTable, rankTable, rankValues): Lookup tables mapping card IDs to
;     display text and base Blackjack point values.
;
; Major Procedures / Code Blocks:
;   - main: Seeds RNG, shows instructions, runs the outer game loop, and handles replay.
;   - PlayRound: Resets hands, manages player turn, manages house turn, and resolves winner.
;   - ResetDeck: Clears the 52-card tracking array when a fresh shuffle is needed.
;   - DealUniqueCard: Selects an undealt card (0..51) from the single deck and marks it used.
;   - PrintCard: Converts a card ID (0..51) into its rank and suit text on the console.
;   - EvaluateHand: Calculates the optimal Blackjack score for a hand, adjusting Aces from
;     11 down to 1 whenever the total exceeds 21.
;   - DisplayHandSummary: Prints all cards currently in a hand followed by its optimal total.
;   - ReadUpperChar: Reads a single character from the keyboard and converts lowercase to upper.
; =========================================================================================

INCLUDE C:\Irvine\Irvine32.inc                                  ; Include Irvine32 definitions and prototypes
INCLUDELIB C:\Irvine\Irvine32.lib                               ; Link against the Irvine32 static library

.data                                                           ; Begin initialized data section

; --- Banner and User Instruction Strings ---
bannerLine      BYTE "============================================================", 0Dh, 0Ah, 0 ; Decorative divider line
titleText       BYTE "        SIMPLIFIED BLACKJACK (SINGLE-DECK EDITION)         ", 0Dh, 0Ah, 0 ; Main game header banner
instrHeader     BYTE "GAME RULES & INSTRUCTIONS:", 0Dh, 0Ah, 0   ; Instructions section title
instrLine1      BYTE "  1. Goal: Get as close to 21 as possible without going over.", 0Dh, 0Ah, 0 ; Rule 1 text
instrLine2      BYTE "  2. Face cards (Jack, Queen, King) are worth 10 points.", 0Dh, 0Ah, 0 ; Rule 2 text
instrLine3      BYTE "  3. Aces count as 11 unless that causes a bust, then 1.", 0Dh, 0Ah, 0 ; Rule 3 text
instrLine4      BYTE "  4. Press 'H' to Hit (take a card) or 'S' to Stand.", 0Dh, 0Ah, 0 ; Rule 4 text
instrLine5      BYTE "  5. House hits on 16 or less and stands on 17 or higher.", 0Dh, 0Ah, 0 ; Rule 5 text

; --- Gameplay Prompt and Status Messages ---
reshuffleMsg    BYTE "[Shuffling a fresh 52-card deck...]", 0Dh, 0Ah, 0 ; Deck reset notification
playerTurnHdr   BYTE 0Dh, 0Ah, "--- YOUR TURN ---", 0Dh, 0Ah, 0 ; Player phase header
houseTurnHdr    BYTE 0Dh, 0Ah, "--- HOUSE TURN ---", 0Dh, 0Ah, 0 ; House phase header
playerHandLbl   BYTE "Your Hand:  ", 0                         ; Label before listing player cards
houseHandLbl    BYTE "House Hand: ", 0                          ; Label before listing house cards
totalLbl        BYTE "  | Total Value: ", 0                   ; Label before numeric hand score
dealtCardMsg    BYTE "Dealt Card: ", 0                          ; Prefix when drawing a single hit card
hitStandPrompt  BYTE "Would you like to (H)it or (S)tand? ", 0  ; Prompt asking player for action
invalidHS       BYTE "Invalid input. Please press H or S.", 0Dh, 0Ah, 0 ; Error message for bad H/S key
playerStandMsg  BYTE "You chose to Stand.", 0Dh, 0Ah, 0         ; Confirmation when player stands
player21Msg     BYTE "You hit 21! Automatically standing...", 0Dh, 0Ah, 0 ; Notice when player reaches 21
houseHitMsg     BYTE "House is under 17 and must Hit...", 0Dh, 0Ah, 0 ; Notice when house draws
houseStandMsg   BYTE "House reaches 17 or higher and Stands.", 0Dh, 0Ah, 0 ; Notice when house stops

; --- Outcome and Replay Messages ---
playerBustMsg   BYTE 0Dh, 0Ah, "RESULT: BUST! Your total exceeded 21. House wins!", 0Dh, 0Ah, 0 ; Player bust outcome
houseBustMsg    BYTE 0Dh, 0Ah, "RESULT: HOUSE BUSTS! House exceeded 21. You win!", 0Dh, 0Ah, 0 ; House bust outcome
playerWinMsg    BYTE 0Dh, 0Ah, "RESULT: YOU WIN! Your hand is closer to 21 than the House.", 0Dh, 0Ah, 0 ; Player win outcome
houseWinMsg     BYTE 0Dh, 0Ah, "RESULT: HOUSE WINS! The House hand is closer to 21.", 0Dh, 0Ah, 0 ; House win outcome
tieGameMsg      BYTE 0Dh, 0Ah, "RESULT: PUSH (TIE)! Both hands have the exact same total.", 0Dh, 0Ah, 0 ; Tie outcome
playAgainPrompt BYTE 0Dh, 0Ah, "Would you like to play again? (Y/N): ", 0 ; Replay prompt
invalidYN       BYTE "Invalid input. Please enter Y or N.", 0Dh, 0Ah, 0 ; Error message for bad Y/N key
farewellMsg     BYTE 0Dh, 0Ah, "Thanks for playing Simplified Blackjack! Goodbye.", 0Dh, 0Ah, 0 ; Exit message

; --- Card Formatting Strings ---
ofText          BYTE " of ", 0                                  ; Connector between rank and suit
commaSpace      BYTE ", ", 0                                    ; Separator between cards in a hand

; --- Suit Name Strings and Lookup Table ---
suitClubs       BYTE "Clubs", 0                                 ; Suit 0 name
suitSpades      BYTE "Spades", 0                                ; Suit 1 name
suitHearts      BYTE "Hearts", 0                                ; Suit 2 name
suitDiamonds    BYTE "Diamonds", 0                              ; Suit 3 name
suitTable       DWORD OFFSET suitClubs, OFFSET suitSpades, OFFSET suitHearts, OFFSET suitDiamonds ; Array of suit pointers

; --- Rank Name Strings and Lookup Table ---
rank2           BYTE "2", 0                                     ; Rank 0 name
rank3           BYTE "3", 0                                     ; Rank 1 name
rank4           BYTE "4", 0                                     ; Rank 2 name
rank5           BYTE "5", 0                                     ; Rank 3 name
rank6           BYTE "6", 0                                     ; Rank 4 name
rank7           BYTE "7", 0                                     ; Rank 5 name
rank8           BYTE "8", 0                                     ; Rank 6 name
rank9           BYTE "9", 0                                     ; Rank 7 name
rank10          BYTE "10", 0                                    ; Rank 8 name
rankJack        BYTE "Jack", 0                                  ; Rank 9 name
rankQueen       BYTE "Queen", 0                                 ; Rank 10 name
rankKing        BYTE "King", 0                                  ; Rank 11 name
rankAce         BYTE "Ace", 0                                   ; Rank 12 name
rankTable       DWORD OFFSET rank2, OFFSET rank3, OFFSET rank4, OFFSET rank5 ; Lookup pointers for ranks 2..5
                DWORD OFFSET rank6, OFFSET rank7, OFFSET rank8, OFFSET rank9 ; Lookup pointers for ranks 6..9
                DWORD OFFSET rank10, OFFSET rankJack, OFFSET rankQueen, OFFSET rankKing ; Lookup pointers for 10..King
                DWORD OFFSET rankAce                            ; Lookup pointer for Ace (index 12)

; --- Base Point Value Table (Index 0..12 maps 2..Ace, Ace starts at 11) ---
rankValues      BYTE 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 11 ; Base point values for each card rank

; --- Single-Deck Tracking and Hand Storage ---
deckUsed        BYTE 52 DUP(0)                                  ; 52-byte flag array (0 = available, 1 = dealt)
cardsDealt      DWORD 0                                         ; Counter of cards dealt since last shuffle
playerHand      BYTE 12 DUP(0)                                  ; Array storing card IDs (0..51) for player
playerCount     DWORD 0                                         ; Number of cards currently in player's hand
houseHand       BYTE 12 DUP(0)                                  ; Array storing card IDs (0..51) for house
houseCount      DWORD 0                                         ; Number of cards currently in house's hand

.code                                                           ; Begin executable code section

; =========================================================================================
; Procedure: main
; Description: Initializes random seed, displays instructions, executes rounds of Blackjack,
;              and handles case-insensitive play-again input until user exits.
; =========================================================================================
main PROC                                                       ; Entry point of the program
    call Randomize                                              ; Seed the random number generator using system clock
    call ShowInstructions                                       ; Display title banner and game rules once at startup

GameLoop:                                                       ; Outer loop for each full round of Blackjack
    mov eax, cardsDealt                                         ; Load count of cards already used in current deck
    cmp eax, 40                                                 ; Check if fewer than 12 cards remain in single deck
    jl StartRound                                               ; If enough cards remain, proceed without reshuffling
    call ResetDeck                                              ; Otherwise reset all 52 card flags for a fresh deck

StartRound:                                                     ; Begin dealing and playing a single hand
    call PlayRound                                              ; Execute player turn, house turn, and winner logic

AskReplay:                                                      ; Loop to validate case-insensitive Y/N replay input
    mov edx, OFFSET playAgainPrompt                             ; Load address of play-again prompt string
    call WriteString                                            ; Display prompt to the user
    call ReadUpperChar                                          ; Read single key and convert lowercase to uppercase
    call Crlf                                                   ; Move cursor to a new line after key press

    cmp al, 'Y'                                                 ; Did the user press 'Y' or 'y'?
    je GameLoop                                                 ; If yes, start a brand new game round
    cmp al, 'N'                                                 ; Did the user press 'N' or 'n'?
    je ExitGame                                                 ; If yes, jump to exit sequence

    mov edx, OFFSET invalidYN                                   ; Load invalid Y/N error message
    call WriteString                                            ; Display error message to user
    jmp AskReplay                                               ; Repeat prompt until valid 'Y' or 'N' is entered

ExitGame:                                                       ; Clean termination sequence
    mov edx, OFFSET bannerLine                                  ; Load decorative border line
    call WriteString                                            ; Print closing border
    mov edx, OFFSET farewellMsg                                 ; Load goodbye message
    call WriteString                                            ; Print farewell message
    exit                                                        ; Terminate program and return control to OS
main ENDP                                                       ; End of main procedure

; =========================================================================================
; Procedure: ShowInstructions
; Description: Prints the formatted game title and rules for the user.
; =========================================================================================
ShowInstructions PROC                                           ; Begin ShowInstructions procedure
    mov edx, OFFSET bannerLine                                  ; Load top border line
    call WriteString                                            ; Print top border
    mov edx, OFFSET titleText                                   ; Load game title text
    call WriteString                                            ; Print game title
    mov edx, OFFSET bannerLine                                  ; Load bottom border line
    call WriteString                                            ; Print bottom border
    mov edx, OFFSET instrHeader                                 ; Load instructions header
    call WriteString                                            ; Print header
    mov edx, OFFSET instrLine1                                  ; Load rule 1
    call WriteString                                            ; Print rule 1
    mov edx, OFFSET instrLine2                                  ; Load rule 2
    call WriteString                                            ; Print rule 2
    mov edx, OFFSET instrLine3                                  ; Load rule 3
    call WriteString                                            ; Print rule 3
    mov edx, OFFSET instrLine4                                  ; Load rule 4
    call WriteString                                            ; Print rule 4
    mov edx, OFFSET instrLine5                                  ; Load rule 5
    call WriteString                                            ; Print rule 5
    mov edx, OFFSET bannerLine                                  ; Load closing divider line
    call WriteString                                            ; Print divider
    ret                                                         ; Return to caller
ShowInstructions ENDP                                           ; End of ShowInstructions procedure

; =========================================================================================
; Procedure: ResetDeck
; Description: Marks all 52 cards in deckUsed as available (0) and resets cardsDealt to 0.
; =========================================================================================
ResetDeck PROC                                                  ; Begin ResetDeck procedure
    mov ecx, 52                                                 ; Set loop counter to 52 cards
    mov esi, 0                                                  ; Initialize array index to 0

ClearLoop:                                                      ; Loop through every card slot in the deck
    mov deckUsed[esi], 0                                        ; Mark card slot as undealt (0)
    inc esi                                                     ; Advance to next card index
    loop ClearLoop                                              ; Decrement ECX and repeat until all 52 cleared

    mov cardsDealt, 0                                           ; Reset total dealt card counter to zero
    mov edx, OFFSET reshuffleMsg                                ; Load reshuffle notification text
    call WriteString                                            ; Inform player that deck has been reshuffled
    ret                                                         ; Return to caller
ResetDeck ENDP                                                  ; End of ResetDeck procedure

; =========================================================================================
; Procedure: DealUniqueCard
; Description: Randomly picks a card ID (0..51) that has not yet been dealt from the single
;              deck, marks it as used, increments cardsDealt, and returns card ID in EAX.
; =========================================================================================
DealUniqueCard PROC                                             ; Begin DealUniqueCard procedure
    cmp cardsDealt, 52                                          ; Safety check in case all 52 cards were exhausted
    jl PickRandom                                               ; If at least one card remains, pick normally
    call ResetDeck                                              ; Otherwise reshuffle deck immediately

PickRandom:                                                     ; Generate candidate card ID
    mov eax, 52                                                 ; Set upper bound for RandomRange (0 to 51)
    call RandomRange                                            ; Generate random integer in EAX (0..51)
    cmp deckUsed[eax], 0                                        ; Check if this exact card was already dealt
    jne PickRandom                                              ; If already used (1), draw another random card

    mov deckUsed[eax], 1                                        ; Mark this card ID as dealt (1) in single deck
    inc cardsDealt                                              ; Increment count of dealt cards
    ret                                                         ; Return unique card ID in EAX
DealUniqueCard ENDP                                             ; End of DealUniqueCard procedure

; =========================================================================================
; Procedure: PrintCard
; Description: Takes a card ID (0..51) in EAX and prints "<Rank> of <Suit>" to the console.
; =========================================================================================
PrintCard PROC                                                  ; Begin PrintCard procedure
    push ebx                                                    ; Preserve EBX register
    push edx                                                    ; Preserve EDX register

    mov edx, 0                                                  ; Clear EDX prior to 32-bit unsigned division
    mov ebx, 13                                                 ; Load divisor 13 (number of ranks per suit)
    div ebx                                                     ; EAX = suit index (0..3), EDX = rank index (0..12)

    push eax                                                    ; Save suit index on stack while printing rank
    mov eax, edx                                                ; Move rank index (0..12) into EAX
    mov edx, rankTable[eax * 4]                                 ; Look up pointer to rank string in table
    call WriteString                                            ; Print rank name (e.g., "Ace", "10", "King")

    mov edx, OFFSET ofText                                      ; Load " of " connector string
    call WriteString                                            ; Print " of "

    pop eax                                                     ; Restore suit index (0..3) from stack
    mov edx, suitTable[eax * 4]                                 ; Look up pointer to suit string in table
    call WriteString                                            ; Print suit name (e.g., "Spades", "Hearts")

    pop edx                                                     ; Restore EDX register
    pop ebx                                                     ; Restore EBX register
    ret                                                         ; Return to caller
PrintCard ENDP                                                  ; End of PrintCard procedure

; =========================================================================================
; Procedure: EvaluateHand
; Description: Computes optimal Blackjack total for a hand array. Counts Aces as 11 first,
;              then subtracts 10 for each Ace while total > 21.
; Receives:    ESI = pointer to hand byte array, ECX = number of cards in hand
; Returns:     EAX = optimal hand point total
; =========================================================================================
EvaluateHand PROC                                               ; Begin EvaluateHand procedure
    push ebx                                                    ; Preserve EBX register
    push ecx                                                    ; Preserve ECX register
    push edx                                                    ; Preserve EDX register
    push esi                                                    ; Preserve ESI register

    mov eax, 0                                                  ; Initialize running hand point total to 0
    mov ebx, 0                                                  ; Initialize count of Aces valued at 11 to 0

SumLoop:                                                        ; Iterate over every card in the hand
    movzx edx, BYTE PTR [esi]                                   ; Load current card ID (0..51) into EDX
    push eax                                                    ; Save running point total on stack
    mov eax, edx                                                ; Move card ID into EAX for division
    mov edx, 0                                                  ; Clear EDX before dividing by 13
    push ecx                                                    ; Preserve loop counter ECX
    mov ecx, 13                                                 ; Load divisor 13 to extract rank index
    div ecx                                                     ; EAX = suit (0..3), EDX = rank index (0..12)
    pop ecx                                                     ; Restore loop counter ECX
    pop eax                                                     ; Restore running point total

    movzx edx, rankValues[edx]                                  ; Look up base point value (2..11) for this rank
    add eax, edx                                                ; Add card's base point value to total
    cmp edx, 11                                                 ; Check if this card is an Ace (base value 11)
    jne NextCard                                                ; If not an Ace, move to next card
    inc ebx                                                     ; Increment count of soft Aces (valued at 11)

NextCard:                                                       ; Advance pointer to next card in hand
    inc esi                                                     ; Move ESI to next byte in hand array
    loop SumLoop                                                ; Repeat until all cards in hand are summed

OptimizeAces:                                                   ; Adjust Aces from 11 to 1 if total exceeds 21
    cmp eax, 21                                                 ; Is current hand total less than or equal to 21?
    jle DoneEval                                                ; If <= 21, hand is optimal and not busted
    cmp ebx, 0                                                  ; Are there any Aces still counted as 11?
    je DoneEval                                                 ; If no soft Aces remain, total cannot be reduced
    sub eax, 10                                                 ; Convert one Ace from 11 points to 1 point (-10)
    dec ebx                                                     ; Decrement count of remaining soft Aces
    jmp OptimizeAces                                            ; Re-check total in case multiple Aces exist

DoneEval:                                                       ; Evaluation complete
    pop esi                                                     ; Restore ESI register
    pop edx                                                     ; Restore EDX register
    pop ecx                                                     ; Restore ECX register
    pop ebx                                                     ; Restore EBX register
    ret                                                         ; Return optimal point total in EAX
EvaluateHand ENDP                                               ; End of EvaluateHand procedure

; =========================================================================================
; Procedure: DisplayHandSummary
; Description: Prints all cards in a hand separated by commas, followed by the hand total.
; Receives:    ESI = pointer to hand array, ECX = card count, EDX = pointer to label string
; =========================================================================================
DisplayHandSummary PROC                                         ; Begin DisplayHandSummary procedure
    push eax                                                    ; Preserve EAX register
    push ebx                                                    ; Preserve EBX register
    push ecx                                                    ; Preserve ECX register
    push esi                                                    ; Preserve ESI register

    call WriteString                                            ; Print hand label ("Your Hand: " or "House Hand: ")
    mov ebx, ecx                                                ; Save total number of cards in EBX
    push esi                                                    ; Save starting address of hand array
    push ecx                                                    ; Save card count for EvaluateHand call

PrintCardsLoop:                                                 ; Loop to print each card in the hand
    movzx eax, BYTE PTR [esi]                                   ; Load card ID (0..51) into EAX
    call PrintCard                                              ; Print rank and suit of current card
    dec ebx                                                     ; Decrement remaining cards to print
    jz CardsPrinted                                             ; If last card was just printed, skip comma
    mov edx, OFFSET commaSpace                                  ; Load ", " separator string
    call WriteString                                            ; Print comma and space between cards
    inc esi                                                     ; Advance to next card in hand
    jmp PrintCardsLoop                                          ; Continue printing remaining cards

CardsPrinted:                                                   ; All cards listed; now print optimal score
    pop ecx                                                     ; Restore card count for EvaluateHand
    pop esi                                                     ; Restore hand array pointer for EvaluateHand
    call EvaluateHand                                           ; Calculate optimal hand total in EAX
    mov edx, OFFSET totalLbl                                    ; Load "  | Total Value: " label
    call WriteString                                            ; Print total label
    call WriteDec                                               ; Print numeric hand total
    call Crlf                                                   ; Move cursor to next line

    pop esi                                                     ; Restore ESI register
    pop ecx                                                     ; Restore ECX register
    pop ebx                                                     ; Restore EBX register
    pop eax                                                     ; Restore EAX register
    ret                                                         ; Return to caller
DisplayHandSummary ENDP                                         ; End of DisplayHandSummary procedure

; =========================================================================================
; Procedure: ReadUpperChar
; Description: Reads one character from keyboard without echo buffer issues, echoes it, and
;              converts lowercase 'a'..'z' to uppercase 'A'..'Z'.
; Returns:     AL = uppercase ASCII character
; =========================================================================================
ReadUpperChar PROC                                              ; Begin ReadUpperChar procedure
    call ReadChar                                               ; Read single key press into AL
    call WriteChar                                              ; Echo pressed character to console screen
    cmp al, 'a'                                                 ; Compare character with lowercase 'a'
    jb DoneUpper                                                ; If below 'a', no case conversion needed
    cmp al, 'z'                                                 ; Compare character with lowercase 'z'
    ja DoneUpper                                                ; If above 'z', no case conversion needed
    sub al, 32                                                  ; Convert lowercase ASCII to uppercase (-32)

DoneUpper:                                                      ; Character normalized
    ret                                                         ; Return uppercase character in AL
ReadUpperChar ENDP                                              ; End of ReadUpperChar procedure

; =========================================================================================
; Procedure: PlayRound
; Description: Runs a complete round of Blackjack: deals player's initial 2 cards, handles
;              Hit/Stand loop, deals house's cards if player didn't bust, runs house < 17
;              hit loop, and compares final scores to announce the winner.
; =========================================================================================
PlayRound PROC                                                  ; Begin PlayRound procedure
    mov playerCount, 0                                          ; Reset player's card count to 0
    mov houseCount, 0                                           ; Reset house's card count to 0

    ; --- Deal Initial Two Cards to Player ---
    mov edx, OFFSET playerTurnHdr                               ; Load player turn section header
    call WriteString                                            ; Display "--- YOUR TURN ---"

    call DealUniqueCard                                         ; Draw first random card for player
    mov playerHand[0], al                                       ; Store first card ID at index 0
    call DealUniqueCard                                         ; Draw second random card for player
    mov playerHand[1], al                                       ; Store second card ID at index 1
    mov playerCount, 2                                          ; Set player card count to 2

    mov esi, OFFSET playerHand                                  ; Point ESI to player's hand array
    mov ecx, playerCount                                        ; Load player's card count (2)
    mov edx, OFFSET playerHandLbl                               ; Load "Your Hand: " label
    call DisplayHandSummary                                     ; Display player's initial hand and total

PlayerDecisionLoop:                                             ; Loop while player decides to Hit or Stand
    mov esi, OFFSET playerHand                                  ; Point ESI to player's hand array
    mov ecx, playerCount                                        ; Load current number of player cards
    call EvaluateHand                                           ; Compute player's current optimal score in EAX

    cmp eax, 21                                                 ; Check if player has reached or exceeded 21
    jg PlayerBusted                                             ; If total > 21, player busts immediately
    je AutoStand21                                              ; If total == 21, automatically stand

    mov edx, OFFSET hitStandPrompt                              ; Load Hit or Stand prompt string
    call WriteString                                            ; Display prompt to user
    call ReadUpperChar                                          ; Read single key and normalize to uppercase
    call Crlf                                                   ; Move to next line

    cmp al, 'H'                                                 ; Did player select Hit?
    je PlayerHits                                               ; If yes, deal another card to player
    cmp al, 'S'                                                 ; Did player select Stand?
    je PlayerStands                                             ; If yes, end player turn and move to house

    mov edx, OFFSET invalidHS                                   ; Load invalid Hit/Stand warning message
    call WriteString                                            ; Print warning message
    jmp PlayerDecisionLoop                                      ; Re-prompt player for valid input

PlayerHits:                                                     ; Handle player drawing a new card
    call DealUniqueCard                                         ; Draw a new unique card into EAX
    mov ebx, playerCount                                        ; Load current card count as next array index
    mov playerHand[ebx], al                                     ; Append new card ID to playerHand array
    inc playerCount                                             ; Increment player's card count

    mov edx, OFFSET dealtCardMsg                                ; Load "Dealt Card: " prefix
    call WriteString                                            ; Print prefix
    call PrintCard                                              ; Print the newly dealt card's rank and suit
    call Crlf                                                   ; Move to next line

    mov esi, OFFSET playerHand                                  ; Point ESI to updated playerHand array
    mov ecx, playerCount                                        ; Load updated card count
    mov edx, OFFSET playerHandLbl                               ; Load "Your Hand: " label
    call DisplayHandSummary                                     ; Print full hand and updated total
    jmp PlayerDecisionLoop                                      ; Re-evaluate hand for bust, 21, or next prompt

AutoStand21:                                                    ; Player reached exactly 21
    mov edx, OFFSET player21Msg                                 ; Load automatic stand message
    call WriteString                                            ; Print message
    jmp StartHouseTurn                                          ; Proceed directly to house turn

PlayerStands:                                                   ; Player elected to stand
    mov edx, OFFSET playerStandMsg                              ; Load stand confirmation message
    call WriteString                                            ; Print confirmation
    jmp StartHouseTurn                                          ; Proceed to house turn

PlayerBusted:                                                   ; Player went over 21
    mov edx, OFFSET playerBustMsg                               ; Load player bust / house wins banner
    call WriteString                                            ; Display outcome message
    ret                                                         ; End round immediately

    ; --- House Turn (Only runs if player did not bust) ---
StartHouseTurn:                                                 ; Begin house dealing phase
    mov edx, OFFSET houseTurnHdr                                ; Load house turn section header
    call WriteString                                            ; Display "--- HOUSE TURN ---"

    call DealUniqueCard                                         ; Draw first random card for house
    mov houseHand[0], al                                        ; Store first card ID at index 0
    call DealUniqueCard                                         ; Draw second random card for house
    mov houseHand[1], al                                        ; Store second card ID at index 1
    mov houseCount, 2                                           ; Set house card count to 2

    mov esi, OFFSET houseHand                                   ; Point ESI to house's hand array
    mov ecx, houseCount                                         ; Load house's card count (2)
    mov edx, OFFSET houseHandLbl                                ; Load "House Hand: " label
    call DisplayHandSummary                                     ; Display house's initial two cards and total

HouseLogicLoop:                                                 ; Loop forcing house to hit under 17
    mov esi, OFFSET houseHand                                   ; Point ESI to house's hand array
    mov ecx, houseCount                                         ; Load house's current card count
    call EvaluateHand                                           ; Compute house's optimal total in EAX

    cmp eax, 21                                                 ; Check if house exceeded 21
    jg HouseBusted                                              ; If total > 21, house busts and player wins
    cmp eax, 17                                                 ; Check if house reached 17 or higher
    jge HouseStands                                             ; If total >= 17, house must stand

    mov edx, OFFSET houseHitMsg                                 ; Load house hit notification message
    call WriteString                                            ; Print notification

    call DealUniqueCard                                         ; Draw a new unique card for house
    mov ebx, houseCount                                         ; Load current house card count as index
    mov houseHand[ebx], al                                      ; Append new card ID to houseHand array
    inc houseCount                                              ; Increment house's card count

    mov edx, OFFSET dealtCardMsg                                ; Load "Dealt Card: " prefix
    call WriteString                                            ; Print prefix
    call PrintCard                                              ; Print house's newly drawn card
    call Crlf                                                   ; Move to next line

    mov esi, OFFSET houseHand                                   ; Point ESI to updated houseHand array
    mov ecx, houseCount                                         ; Load updated house card count
    mov edx, OFFSET houseHandLbl                                ; Load "House Hand: " label
    call DisplayHandSummary                                     ; Print updated house hand and total
    jmp HouseLogicLoop                                          ; Re-evaluate house total against 17 and 21

HouseBusted:                                                    ; House went over 21
    mov edx, OFFSET houseBustMsg                                ; Load house bust / player wins banner
    call WriteString                                            ; Display outcome message
    ret                                                         ; End round immediately

HouseStands:                                                    ; House reached 17..21 and stands
    mov edx, OFFSET houseStandMsg                               ; Load house stands message
    call WriteString                                            ; Print message

    ; --- Compare Final Hand Totals ---
    mov esi, OFFSET playerHand                                  ; Point ESI to playerHand array
    mov ecx, playerCount                                        ; Load player card count
    call EvaluateHand                                           ; Compute player's final score in EAX
    mov ebx, eax                                                ; Store player's final score in EBX

    mov esi, OFFSET houseHand                                   ; Point ESI to houseHand array
    mov ecx, houseCount                                         ; Load house card count
    call EvaluateHand                                           ; Compute house's final score in EAX

    cmp ebx, eax                                                ; Compare player score (EBX) vs house score (EAX)
    jg PlayerWins                                               ; If player > house, player wins
    jl HouseWins                                                ; If player < house, house wins

    mov edx, OFFSET tieGameMsg                                  ; Otherwise scores are equal (push/tie)
    call WriteString                                            ; Display tie message
    ret                                                         ; End round

PlayerWins:                                                     ; Player closer to 21 than house
    mov edx, OFFSET playerWinMsg                                ; Load player wins banner
    call WriteString                                            ; Display player win message
    ret                                                         ; End round

HouseWins:                                                      ; House closer to 21 than player
    mov edx, OFFSET houseWinMsg                                 ; Load house wins banner
    call WriteString                                            ; Display house win message
    ret                                                         ; End round
PlayRound ENDP                                                  ; End of PlayRound procedure

END main                                                        ; Specify program entry point and end assembly
