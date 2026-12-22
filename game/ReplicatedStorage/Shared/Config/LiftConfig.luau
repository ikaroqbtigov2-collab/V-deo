--!strict
-- The lift: a hero who flies on a car carries one who does not. Studs and seconds.

return {
	-- offering
	OfferRange = 42, -- the magnet pulls an ally up from this far, seen from above
	NearRange = 140, -- with an ally this close the hand may go out; it stays out until taken or drawn back
	Above = -6, -- the pilot is at least this much over the ally (a little under is fine: a rooftop)...
	Below = 45, -- ...and at most this much
	-- asking for one: the ally presses the key first
	AskRange = 160,
	AskSeconds = 12, -- the pilot's hand within this time takes them at once
	AskAgain = 2,
	-- getting on
	RunSpeed = 55, -- the way to the side of the car, on foot and through the air
	RunMin = 0.14,
	RunMax = 0.85,
	SlowTo = 95, -- the pilot's speed at which someone may still be taken: the car stops for them
	-- in the air
	Settle = 0.4, -- after getting on, before the key lets go again
	Cooldown = 0.8,
	-- getting off
	LeapOut = 20,
	LeapUp = 16,
	Keep = 0.85, -- share of the car's speed the body keeps
	EjectUp = 58, -- the jump on the eye beams
	StrongHit = 40, -- a push harder than this tears the passenger off
}
