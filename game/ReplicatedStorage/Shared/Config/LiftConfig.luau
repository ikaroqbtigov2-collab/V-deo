--!strict
-- The lift: a hero who flies on a car carries one who does not. Studs and seconds.

return {
	-- offering
	OfferRange = 16, -- an ally this close, seen from above
	KeepRange = 28, -- farther than this from every ally, the offer ends
	OfferSeconds = 6,
	Low = 15, -- the pilot's root over the ground: from here a hand reaches down (riding low is 9)
	Above = 1, -- the pilot is at least this much over the ally...
	Below = 15, -- ...and at most this much
	-- getting on
	RunSpeed = 36, -- the steps to the side of the car
	RunMin = 0.14,
	RunMax = 0.5,
	SlowTo = 30, -- the pilot's speed at which someone may still grab the hand
	-- in the air
	FlySeconds = 22, -- the whole ride with someone on it (alone it is AbilityKit's metalRide.maxTime)
	Settle = 0.4, -- after getting on, before the key lets go again
	Cooldown = 0.8,
	-- getting off
	LeapOut = 20,
	LeapUp = 16,
	Keep = 0.85, -- share of the car's speed the body keeps
	EjectUp = 58, -- the jump on the eye beams
	StrongHit = 40, -- a push harder than this tears the passenger off
}
