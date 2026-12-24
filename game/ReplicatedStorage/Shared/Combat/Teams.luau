--!strict
-- Who is on whose side (pure; tested). A match has two teams, "Hero" and "Variant"; "Lobby" and "Dummy" are the people
-- in the lobby and the training figures. "Neutral" is a third one that no match ever gives out: only the test menu puts
-- somebody in it (DebugService, "Neutral"). In it
--   * the bots ignore them: never a target, and a blow that passes through them does nothing;
--   * they can hurt everybody, also somebody else in the neutral team, and be hurt by other people;
--   * they can help everybody (heal, shield, a lift), and be helped by other people;
--   * they may be any hero or any variant, count for no side and always come back.
-- What somebody IS (their moves, their speed, what the city makes of them) is the kind, not the team.

local Teams = {}

Teams.Neutral = "Neutral"

export type Side = { team: string, player: any, seat: any } -- a Combatant is one

-- "Hero" | "Variant" for whoever plays, neutral or not; "Lobby" and "Dummy" stay what they are.
function Teams.role(team: string?, kind: string?): string?
	return if team == Teams.Neutral then kind else team
end

-- The same, from the attributes of a player, a bot's seat or a body.
function Teams.of(who: Instance): string?
	return Teams.role(who:GetAttribute("Team") :: any, who:GetAttribute("Kind") :: any)
end

local function bot(s: Side): boolean
	return s.player == nil and s.seat ~= nil
end

-- One of them is neutral and the other one is a bot: it takes no notice of them.
local function ignored(a: Side, b: Side): boolean
	return b.team == Teams.Neutral and bot(a)
end

-- May `a` hurt `b`, both of them playing?
function Teams.rivals(a: Side, b: Side): boolean
	if ignored(a, b) then
		return false
	end
	return a.team ~= b.team or a.team == Teams.Neutral
end

-- Does what `a` does for friends (healing, a shield, a lift) reach `b`?
function Teams.friends(a: Side, b: Side): boolean
	if a.team == Teams.Neutral or b.team == Teams.Neutral then
		return a.team ~= "Lobby" and b.team ~= "Lobby" and a.team ~= "Dummy" and b.team ~= "Dummy" and not ignored(a, b)
	end
	return a.team == b.team and a.team ~= "Dummy"
end

return Teams
