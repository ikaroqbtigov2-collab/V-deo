local City = game:GetService("ReplicatedStorage").Shared.City
local R, L = require(City.TrafficRules), require(City.CityLayout)
local tl = R.allTimelines()
local list = R.vehicles(tl)
local n, per = {}, {}
for _, v in list do n[v.kind] = (n[v.kind] or 0) + 1 local id = L.Routes[v.route].id per[id] = (per[id] or "") .. " " .. v.kind end
for k, c in n do print(k, c) end
for k, c in per do print(k, c, tl[1] and "") end
-- place: continuous, near the lane, unit heading
local worstJump, worstOff, worstTurn, worstBack = 0, 0, 0, 0
for _, v in list do
	if v.kind == "bus" or v.kind == "truck" or v.kind == "car" then
		local lp, ld
		for t = 0, tl[v.route].period, 0.05 do
			local p, d = R.place(v, tl, t)
			local q = R.vehicleAt(v, tl, t)
			worstOff = math.max(worstOff, (p - q).Magnitude)
			if lp then worstJump = math.max(worstJump, (p - lp).Magnitude) worstTurn = math.max(worstTurn, math.deg(math.acos(math.clamp(d:Dot(ld), -1, 1)))) worstBack = math.min(worstBack, (p - lp):Dot(d)) end
			lp, ld = p, d
		end
	end
end
print("salto", worstJump, "fora da faixa", worstOff, "giro/quadro", worstTurn, "ré", worstBack)
-- passengers
local Rd = require(City.Riders)
local hist, same = {}, true
for lap = 0, 400 do local c = Rd.count("BigRing_0", lap) hist[c] = (hist[c] or 0) + 1 same = same and #Rd.inside("bus", "BigRing_0", lap) == c + 1 end
local s = "" for c = 0, Rd.MOST do s ..= `{c}:{hist[c] or 0} ` end
print("lugares", Rd.SEATS, "max", Rd.MOST, same, s)
print(#Rd.inside("van", "x", 1), #Rd.inside("truck", "x", 1), #Rd.inside("car", "x", 1))
