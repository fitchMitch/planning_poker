# Game Platform

A platform that hosts multiple types of games. Users register on the platform, then create, join, or leave Games of a given GameType.

## Language

**Platform**:
The product as a whole. Hosts multiple GameTypes that Users can play.

**GameType**:
A generic kind of game offered by the Platform (e.g. Planning Poker). Defines the rules; distinct from any specific instance being played.
_Avoid_: Game (when meaning the type rather than an instance)

**Game**:
A specific instance of a GameType being played by a group of Participants. Identified by a name, unique across the whole Platform, chosen by its Creator at creation time. May carry a free-text Description, set by the Creator at creation time and optional. Locatable by its name, by its URL, or via the public listing — but none of these grant entry directly; becoming a Participant always requires a JoinRequest.
_Avoid_: Partie, Session, Room

**User**:
An account registered on the Platform. Has a site-wide Role: Admin or Member.
_Avoid_: Player, Account

**Role**:
A User's site-wide administration level: Admin or Member. Independent from Creator and Participant, which are Game-scoped distinctions on a different field.
_Avoid_: Player (a Planning Poker term, see below)

**Participant**:
A User taking part in a specific Game. A Participant who has left remains on record — becoming a past Participant — so a User's participation history in a Game is never lost; "taking part" means an active Participant specifically (one who has not left).
_Avoid_: Player (a Planning Poker term, see below)

**Creator**:
The Participant who created a Game. A distinguishing role among Participants, not a separate entity.

**JoinRequest**:
A request submitted by a User to ask to become a Participant in a Game.
_Avoid_: Candidature, Demande

**Lobby**:
The state of a Game before it has started. Participants can join and leave freely.

**InProgress**:
The state of a Game once it has started.

**Ended**:
The state of a Game once it is over: it has no Participants left, or its Creator has finished it. A Game never leaves this state and is never deleted — its name stays reserved forever, so no future Game can reuse it.

## Planning Poker

Terms specific to the Planning Poker GameType.

**Ticket**:
A subject whose effort the team estimates during a Planning Poker Game. Has a title, and may carry a description and a link.

**Card**:
A value a Player can vote with: 0, 1, 2, 3, 5, 8, 13, 21, `?` (does not know) or `☕` (asks for a break). Every Game uses the same set.

**Estimate**:
The numeric Card the Creator settles on for a Ticket. It need not be unanimous; `?` and `☕` can never be an Estimate.
_Avoid_: Result, Score

**Player**:
A Participant who votes. Every Participant is a Player by default.

**Spectator**:
A Participant who follows the Game without voting.

## Rules

- Joining a Game requires being a registered User; anonymous access is not yet decided.
- All Games are listed publicly; there is no private/unlisted Game.
- Becoming a Participant always requires a JoinRequest, even when the Game was located by a known name or URL — there is no direct-join path.
- A User may submit at most 2 JoinRequests per Game (1 initial attempt + 1 retry after a rejection) within a single cycle. A cycle runs from the User's first JoinRequest for that Game (or their first since they last left it) until they leave again — rejoining after leaving starts a fresh cycle with a fresh 2-attempt allowance, under the same entry rules as the first time. The initial attempt may be accepted or rejected by the Creator or any current Participant; the retry may only be accepted or rejected by the Creator. After the retry is rejected, the User is permanently barred from that Game: not being a Participant, they cannot leave it to start a new cycle.
- If two decisions are recorded on the same JoinRequest near-simultaneously, the first one recorded is final; any later decision on that same request has no effect.
- A User can be a Participant in at most one Game at a time. Attempting to join another Game while already a Participant is rejected; the User must leave their current Game first. This also applies to creating a Game: a User already a Participant elsewhere cannot create a new one.
- Creating a Game makes its Creator a Participant immediately, with no JoinRequest — the JoinRequest requirement applies to joining an existing Game, not to the act of creating one.
- A Game's name must be unique across the whole Platform (not just within a GameType), forever — even once the Game has Ended, its name cannot be reused by a new Game.
- A Game moves to the Ended state when its last Participant leaves. It is never deleted.
- If the Creator leaves a Game that is still in the Lobby state, the Game moves to Ended immediately, even if other Participants remain (they are removed from the Game too).
- If the Creator leaves a Game that is InProgress, they must delegate the Creator role to another Participant. If delegated explicitly as part of leaving, that Participant becomes Creator immediately; otherwise the Creator role is immediately assigned at random among the remaining Participants.
- A Participant judged inactive for too long leaves automatically — this is the same leaving as an explicit departure, with the same consequences (Game moves to Ended if they were the last Participant; Creator delegation rules apply if they were the Creator), just triggered by the Platform instead of the User.
- In Planning Poker, only the Creator runs the session: starting the Game, choosing the Ticket, revealing the votes, restarting a vote and settling the estimate.
- In Planning Poker, votes are hidden from other Participants until they are revealed.
- Only the Creator adds, changes or removes Tickets, both in Lobby and InProgress. A Ticket with an Estimate cannot be removed.
- A Planning Poker Game can start once it has at least one Ticket and one Player.
- Only one Ticket is voted on at a time. The Creator picks it in any order, and may set a Ticket aside and come back to it later.
- Each Participant, the Creator included, chooses to be a Player or a Spectator, and may switch at any time, except that one who has a vote in the open vote cannot switch until that vote closes.
- JoinRequests can be submitted and accepted while a Game is InProgress. A Player who joins while a vote is open may vote at once.
- The Creator may reveal once at least one vote is cast; there is no automatic reveal. Until then a Player may change their Card, and others only see that they have voted.
- Once revealed, votes are frozen: the Creator either restarts the vote or settles the Estimate.
- Only a Ticket's Estimate is kept: its votes are discarded when the vote is restarted or the Estimate is settled.
- The Creator may finish a Planning Poker Game that is InProgress once no vote is open and at least one Ticket has an Estimate. Unestimated Tickets may remain; the Creator confirms after being told how many. A Game in Lobby cannot be finished: the Creator leaves it instead.
- Finishing a Game moves it to Ended at once: every Participant leaves it and is free to create or join another, and pending JoinRequests can no longer be accepted.
- Once a Planning Poker Game is Ended, however it ended, every User who was ever a Participant in it may view its Tickets and Estimates, read-only. No other User may.
- A vote cast by a Participant who then leaves, explicitly or through inactivity, still counts in the open vote.
- When the Creator role passes to another Participant, any open vote continues and the new Creator stays a Player or a Spectator as before.
- The Creator may abandon an open vote: its votes are discarded and the Ticket keeps its previous Estimate, if any.
- Until the Game is Ended, the Creator may open a new vote on an estimated Ticket. The old Estimate stands until a new one is settled; an Estimate cannot be edited without a vote.
- A User has at most one vote in an open vote. One who leaves and comes back before the reveal may change it as a Player; as a Spectator, their earlier vote still counts.
- At reveal, each Card is shown with its voter's identity (their email address), and a voter who has left is marked as such.
- The Ticket under vote cannot be removed without first abandoning the vote. Its title, description and link may still be edited, keeping the votes.
- If the last Participant leaves while a vote is open, its votes are discarded; each Ticket keeps only its last settled Estimate, if any.
