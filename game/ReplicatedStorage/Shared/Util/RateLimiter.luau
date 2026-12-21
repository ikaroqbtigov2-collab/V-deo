--!strict
-- Token bucket per key (usually a Player). Pure apart from the clock, which can be injected.

export type RateLimiter = {
	allow: (self: RateLimiter, key: any) -> boolean,
	forget: (self: RateLimiter, key: any) -> (),
}

type Bucket = { tokens: number, last: number }

local RateLimiter = {}
RateLimiter.__index = RateLimiter

-- capacity: burst size; perSecond: refill rate; clock: optional time source (default os.clock)
function RateLimiter.new(capacity: number, perSecond: number, clock: (() -> number)?): RateLimiter
	local self = setmetatable({
		_capacity = capacity,
		_rate = perSecond,
		_clock = clock or os.clock,
		_buckets = {} :: { [any]: Bucket },
	}, RateLimiter)
	return (self :: any) :: RateLimiter
end

function RateLimiter.allow(self: any, key: any): boolean
	local now = self._clock()
	local bucket: Bucket? = self._buckets[key]
	if bucket == nil then
		bucket = { tokens = self._capacity, last = now }
		self._buckets[key] = bucket
	end
	assert(bucket)
	bucket.tokens = math.min(self._capacity, bucket.tokens + (now - bucket.last) * self._rate)
	bucket.last = now
	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

function RateLimiter.forget(self: any, key: any)
	self._buckets[key] = nil
end

return RateLimiter
