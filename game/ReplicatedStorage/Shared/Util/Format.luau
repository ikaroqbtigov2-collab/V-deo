--!strict
-- Player-facing formatting in Brazilian Portuguese.

local Format = {}

-- 1500 -> "1.500"
function Format.number(n: number): string
	local negative = n < 0
	local digits = tostring(math.floor(math.abs(n)))
	local out = digits:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if out:sub(1, 1) == "." then
		out = out:sub(2)
	end
	return if negative then "-" .. out else out
end

-- 75 -> "1:15"
function Format.clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

function Format.credits(n: number): string
	return Format.number(n) .. " Créditos"
end

return Format
