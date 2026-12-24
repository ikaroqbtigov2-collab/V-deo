--!strict
-- Emotes: the baked dance against the page it came from, who may dance and when it ends, the wheel in the
-- profile, the shop's rules and the pieces the client needs. Edit mode only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

-- docs/animacoes at some frames: x y z qx qy qz qw (tools/export_dance.mjs)
local SAMPLES: { [string]: { any } } = {
	danca = {
		{ f = 0, T = { 0, 0, 0, 0, 0, 0, 1 }, H = { 0, 1, 0, -0.1219, 0, 0, 0.9925 }, RA = { 1.0946, 0.3982, -0.0248, 0.0251, 0.0022, 0.0887, 0.9957 }, LA = { -1.0946, 0.3982, -0.0248, 0.0251, -0.0022, -0.0887, 0.9957 }, RL = { 1, -1, 0, 0, 0, 0, 1 }, LL = { -1, -1, 0, 0, 0, 0, 1 } },
		{ f = 160, T = { 0, -0.0468, 0.0087, 0.0044, 0, 0, 1 }, H = { 0, 1, 0, 0.0293, 0, 0, 0.9996 }, RA = { 1.9677, 1.0101, -0.7261, 0.0843, -0.1156, -0.79, 0.5962 }, LA = { -1.9677, 1.0101, -0.7261, 0.0843, 0.1156, 0.79, 0.5962 }, RL = { 1, -1, 0, 0, 0, 0, 1 }, LL = { -1, -1, 0, 0, 0, 0, 1 } },
		{ f = 320, T = { -0.226, -0.052, 0.0013, 0.0006, 0, 0.0417, 0.9991 }, H = { 0, 1, 0, -0.0092, 0.0154, 0.1205, 0.9925 }, RA = { 1.9348, 1.28, -0.7175, 0.0873, -0.0873, -0.7017, 0.7017 }, LA = { -1.9344, 1.2741, -0.7177, 0.0875, 0.0876, 0.7019, 0.7014 }, RL = { 1.0019, -0.7195, -0.015, 0.0214, 0.0056, 0.254, 0.967 }, LL = { -1.1547, -1.0017, -0.0081, -0.0006, 0, 0.0586, 0.9983 } },
		{ f = 481, T = { -0.329, -0.3831, -0.0667, -0.0334, 0.0014, 0.0408, 0.9986 }, H = { 0, 1, 0, -0.0577, 0, 0, 0.9983 }, RA = { 1.7673, 0.3609, -0.0253, 0.0125, 0.0213, 0.8628, 0.5049 }, LA = { -1.4734, -0.0265, -0.025, 0.0182, -0.0172, -0.6868, 0.7264 }, RL = { 1.5161, -1.0511, -0.5739, -0.3935, 0.1714, -0.3607, 0.8281 }, LL = { -1.3072, -1.0325, -0.0009, -0.0013, -0.0001, 0.1, 0.995 } },
		{ f = 641, T = { -0.3069, -0.2003, -0.0432, -0.0217, 0.0012, 0.0535, 0.9983 }, H = { 0, 1, 0, 0.0122, 0.1039, 0.0702, 0.992 }, RA = { 2.0218, 1.6464, -0.1779, -0.0072, 0.0208, 0.9448, -0.327 }, LA = { -2.0218, 1.6464, -0.1779, 0.0072, 0.0208, 0.9448, 0.327 }, RL = { 1.0016, -0.6179, -0.1218, -0.3644, 0.02, -0.0509, 0.9296 }, LL = { -1.2204, -1.0236, 0, 0, 0, 0.0768, 0.997 } },
		{ f = 801, T = { 0.493, -0.0876, -0.0036, -0.0188, -0.6818, -0.0176, 0.7311 }, H = { 0, 1, 0, 0.0753, 0.0718, -0.0054, 0.9946 }, RA = { 1.5559, 0.9925, -0.6051, 0.7015, 0.0467, 0.7056, 0.0888 }, LA = { -1.0209, 0.4711, 0.0078, -0.1305, -0.0039, -0.0297, 0.991 }, RL = { 0.5062, -0.9973, 0.9967, -0.0013, -0.7058, -0.0002, 0.7084 }, LL = { 0.4127, -0.9841, -1.0004, 0.0117, -0.6936, 0.0125, 0.7201 } },
		{ f = 961, T = { 0, 0.0154, 0.0864, 0.0433, 0, 0, 0.9991 }, H = { 0, 1, 0, 0.0462, 0, 0, 0.9989 }, RA = { 1.1219, -0.2002, -0.5573, 0.9616, 0.0698, -0.0472, 0.2611 }, LA = { -1.1219, -0.2002, -0.5573, 0.9616, -0.0698, 0.0472, 0.2611 }, RL = { 0.9998, -0.9925, 0.0146, -0.0013, -0.0146, 0.0005, 0.9999 }, LL = { -1, -0.9962, -0.0062, 0, -0.0062, 0, 1 } },
		{ f = 1122, T = { -0.0531, -0.0817, -0.0102, -0.0026, -0.0733, 0.0348, 0.9967 }, H = { 0, 1, 0, -0.0094, -0.0878, 0.0618, 0.9942 }, RA = { 1.7507, -0.4717, -0.2778, 0.0629, 0.105, 0.8471, 0.5171 }, LA = { -1.5595, -0.5124, -0.3786, 0.1355, -0.1476, -0.7217, 0.6625 }, RL = { 0.9893, -0.7663, 0.0783, 0.0188, -0.0025, 0.1517, 0.9882 }, LL = { -0.979, -0.9719, -0.0788, -0.0194, -0.0014, -0.0052, 0.9998 } },
		{ f = 1282, T = { -0.3116, -0.0872, -0.0398, -0.02, 0.0011, 0.0559, 0.9982 }, H = { 0, 1, 0, -0.0414, 0.0371, 0.0776, 0.9954 }, RA = { 2.0334, 1.6098, -0.1685, -0.0068, 0.0205, 0.9514, -0.3071 }, LA = { -2.0334, 1.6098, -0.1685, 0.0068, 0.0205, 0.9514, 0.3071 }, RL = { 0.6777, -1.0693, 0.1879, -0.1891, 0.0983, -0.4539, 0.8652 }, LL = { -1.2034, -1.0209, -0.0001, 0, -0.0001, 0.0724, 0.9974 } },
		{ f = 1442, T = { -0.2059, -0.1576, -0.0423, -0.0238, -0.1739, -0.0131, 0.9844 }, H = { 0, 1, 0, -0.0001, -0.0026, 0.033, 0.9995 }, RA = { 2.026, 1.6335, -0.1746, -0.0071, 0.0207, 0.9472, -0.32 }, LA = { -2.026, 1.6335, -0.1746, 0.0071, 0.0207, 0.9472, 0.32 }, RL = { 0.9329, -0.5591, -0.0447, -0.2028, 0.0073, -0.0358, 0.9785 }, LL = { -1.1779, -1.0086, -0.3849, -0.0366, -0.2071, 0.0761, 0.9747 } },
		{ f = 1602, T = { -0.0678, -0.2735, -0.038, -0.0252, 0.1914, 0.0296, 0.9807 }, H = { 0, 1, 0, -0.0557, 0.0138, 0.0008, 0.9984 }, RA = { 2.0227, 1.6439, -0.1773, -0.0072, 0.0208, 0.9452, -0.3256 }, LA = { -2.0227, 1.6439, -0.1773, 0.0072, 0.0208, 0.9452, 0.3256 }, RL = { 0.5853, -0.144, -0.4907, -0.2763, 0.084, 0.3072, 0.9068 }, LL = { -1.0139, -0.9677, 0.2044, -0.0384, 0.1853, 0.0429, 0.981 } },
		{ f = 1763, T = { 0.0942, -0.3046, 0.02, 0.0362, 0.8702, 0.0319, -0.4902 }, H = { 0, 1, 0, -0.0227, 0.0307, 0.0007, 0.9993 }, RA = { 2.0218, 1.6464, -0.1779, -0.0072, 0.0208, 0.9448, -0.327 }, LA = { -2.0218, 1.6464, -0.1779, 0.0072, 0.0208, 0.9448, 0.327 }, RL = { -0.2137, -0.4299, 0.984, 0.2436, 0.8074, 0.3258, -0.4274 }, LL = { 0.553, -0.9958, -0.8559, 0.0266, 0.8863, -0.0245, -0.4617 } },
	},
	konton = {
		{ f = 0, T = { 0, -0.04, 0, 0, 0, 0, 1 }, H = { 0, 1, 0, 0, 0, 0, 1 }, RA = { 1.2968, 0.0335, -0.0764, 0.0684, 0.0276, 0.3735, 0.9247 }, LA = { -1.2968, 0.0335, -0.0764, 0.0684, -0.0276, -0.3735, 0.9247 }, RL = { 1.001, -0.9749, -0.0015, -0.0306, 0, -0.0204, 0.9993 }, LL = { -1.0011, -1.0017, 0, 0, 0, 0.0204, 0.9998 } },
		{ f = 129, T = { 0.1024, -0.0356, -0.007, 0.0074, 0.3421, -0.0305, 0.9391 }, H = { 0, 1, 0, -0.0299, -0.2749, 0.0096, 0.961 }, RA = { 1.0771, 0.6979, -0.8898, 0.7608, -0.1835, 0.1482, 0.6046 }, LA = { -1.0574, 0.4332, 0.1489, -0.0505, 0.0028, -0.0561, 0.9971 }, RL = { 0.9857, -0.9625, -0.2991, -0.0519, 0.0868, -0.0231, 0.9946 }, LL = { -0.9056, -0.9586, 0.2997, 0.0534, 0.0868, 0.0029, 0.9948 } },
		{ f = 257, T = { -0.0671, 0.0983, 0.0088, 0.0046, -0.0154, 0.0115, 0.9998 }, H = { 0, 1, 0, 0.0043, -0.0001, 0.0228, 0.9997 }, RA = { 2.0024, 1.1876, -0.0739, -0.0039, 0.0368, 0.9993, 0.0049 }, LA = { -2.0024, 1.1876, -0.0739, 0.0039, 0.0368, 0.9993, -0.0049 }, RL = { 0.9483, -0.5725, -0.6656, -0.3806, 0.0019, 0.0108, 0.9247 }, LL = { -1.0409, -0.9379, -0.0191, -0.0226, 0.0021, 0.0292, 0.9993 } },
		{ f = 386, T = { -0.336, -0.2636, -0.0756, -0.0345, -0.0477, 0.0727, 0.9956 }, H = { 0, 1, 0, -0.0581, 0.0554, 0.0554, 0.9952 }, RA = { 1.5082, 0.0276, -0.025, 0.0175, 0.0178, 0.7122, 0.7015 }, LA = { -1.7001, 0.274, -0.025, 0.014, -0.0208, -0.8291, 0.5585 }, RL = { 0.8208, -0.7723, 0.0231, 0.0348, 0.0002, 0.3162, 0.948 }, LL = { -1.1596, -0.8815, -0.0286, -0.0071, 0.0002, -0.0642, 0.9979 } },
		{ f = 514, T = { 0.2644, -0.0652, -0.091, -0.0396, -0.2035, 0.0333, 0.9777 }, H = { 0, 1, 0, 0.0166, 0.1386, 0.0393, 0.9894 }, RA = { 1.9293, 1.035, -0.7259, 0.1004, -0.1462, -0.8115, 0.5568 }, LA = { -1.9293, 1.035, -0.7259, 0.1004, 0.1462, 0.8115, 0.5568 }, RL = { 1.2734, -0.9951, 0.279, 0.0334, -0.1189, -0.0651, 0.9902 }, LL = { -0.1897, -0.5952, -0.2068, -0.272, -0.0896, -0.6009, 0.7463 } },
		{ f = 643, T = { 0.0683, 0.1013, -0.0592, -0.03, -0.029, -0.0129, 0.999 }, H = { 0, 1, 0, 0.0283, 0.0087, -0.0026, 0.9996 }, RA = { 1.4258, -0.1124, -0.2121, 0.081, 0.0531, 0.504, 0.8582 }, LA = { -1.3174, 0.1287, -0.1642, 0.6438, -0.1759, 0.5151, 0.5379 }, RL = { 1.0354, -0.9755, 0.0057, 0.0013, 0.0059, -0.0278, 0.9996 }, LL = { -0.9456, -0.5981, -0.5811, -0.3702, 0.0037, -0.0099, 0.9289 } },
		{ f = 771, T = { -0.3391, 0.0388, 0.0518, 0.0261, -0.0018, 0.0697, 0.9972 }, H = { 0, 1, 0, 0.0542, 0.0028, -0.0523, 0.9972 }, RA = { 2.038, 1.3021, -0.5641, 0.1619, -0.143, -0.6464, 0.7318 }, LA = { -2.038, 1.3021, -0.5641, 0.1619, 0.143, 0.6464, 0.7318 }, RL = { 0.6498, -0.2373, 0.0086, 0.0259, 0.0018, 0.353, 0.9353 }, LL = { -1.2012, -0.9042, 0.0021, 0.0001, 0.0013, 0.077, 0.997 } },
		{ f = 900, T = { 0, -0.0574, -0.0051, -0.0025, 0, 0, 1 }, H = { 0, 1, 0, -0.031, 0, 0, 0.9995 }, RA = { 2.3191, 1.2765, -0.4865, -0.1044, 0.1618, 0.8664, -0.4607 }, LA = { -2.3191, 1.2765, -0.4865, 0.1044, 0.1618, 0.8664, 0.4607 }, RL = { 1.0023, -0.9884, -0.0007, -0.0028, 0.0003, -0.0204, 0.9998 }, LL = { -1.002, -0.9991, 0.0003, 0, 0.0002, 0.0206, 0.9998 } },
		{ f = 1028, T = { 0, -0.0238, 0.0491, 0.0246, 0, 0, 0.9997 }, H = { 0, 1, 0, 0.0484, 0, 0, 0.9988 }, RA = { 1.3403, 1.3676, -0.8716, -0.5453, 0.375, 0.5995, -0.4501 }, LA = { -1.3403, 1.3676, -0.8716, 0.5453, 0.375, 0.5995, 0.4501 }, RL = { 1.0004, -1.0016, 0, 0, 0, -0.0202, 0.9998 }, LL = { -1.0002, -0.9998, 0, -0.0004, 0, 0.0198, 0.9998 } },
		{ f = 1157, T = { 0.1142, -0.0153, -0.0336, -0.0308, -0.5151, -0.0185, 0.8564 }, H = { 0, 1, 0, 0.0334, 0.3377, -0.012, 0.9406 }, RA = { 1.0076, 0.3884, 0.0688, -0.1541, -0.0183, 0.0562, 0.9863 }, LA = { -1.3233, 0.6768, -0.3695, 0.4301, 0.0615, 0.3565, 0.8271 }, RL = { 0.5794, -0.8895, 0.8949, -0.2524, -0.4704, -0.3846, 0.7531 }, LL = { -0.3758, -0.9891, -0.904, 0.0016, -0.5443, -0.0034, 0.8389 } },
		{ f = 1286, T = { 0.6153, 0.1714, 0.1108, 0.0295, 0.4105, 0.0696, 0.9087 }, H = { 0, 1, 0, 0.0244, 0.2048, 0.0314, 0.978 }, RA = { 1.9049, 0.5026, -0.025, 0.0095, 0.0232, 0.9247, 0.3798 }, LA = { -1.3702, -0.1104, -0.025, 0.0202, -0.0147, -0.5871, 0.8091 }, RL = { 1.4209, -0.7958, -0.7075, -0.0052, 0.4023, -0.0478, 0.9142 }, LL = { -0.2937, -0.5804, 0.3529, -0.2093, 0.2217, 0.1234, 0.9443 } },
		{ f = 1414, T = { 0.2506, -0.0871, 0.1413, 0.0681, -0.0533, -0.0533, 0.9948 }, H = { 0, 1, 0, -0.0503, 0.0453, 0.037, 0.997 }, RA = { 2.0599, 0.5992, -0.1672, 0.0211, 0.059, 0.9394, 0.3369 }, LA = { -1.3803, -0.1205, -0.1596, 0.0942, -0.0679, -0.5808, 0.8057 }, RL = { 1.1541, -0.9929, 0.0308, -0.0234, -0.0023, -0.0595, 0.998 }, LL = { -0.7945, -0.3867, 0.0814, 0.3488, -0.0022, -0.1631, 0.9229 } },
	},
}

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local EmoteData = t.fresh(Shared.Config.EmoteData)
	local EmotePose = t.fresh(Shared.Combat.EmotePose)
	local EmoteSound = t.fresh(Shared.Lobby.EmoteSound)
	local RigAnimator = t.fresh(Shared.Combat.RigAnimator)
	local RigPreview = t.fresh(Shared.Lobby.RigPreview)
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local HeroData = t.fresh(Shared.Config.HeroData)
	local Schema = t.fresh(ServerScriptService.Rules.ProfileSchema)
	local ShopService = t.fresh(ServerScriptService.Services.ShopService)
	local EmoteService = t.fresh(ServerScriptService.Services.EmoteService)
	local ID = "HandOnChin"

	local function turn(a: CFrame, b: CFrame): number
		local _, angle = (a.Rotation:Inverse() * b.Rotation):ToAxisAngle()
		return math.deg(math.min(angle, 2 * math.pi - angle))
	end

	t.test("dança no jogo = dança da página, e o começo encaixa no fim", function()
		for _, def in EmoteData.List do
			t.ok(EmotePose.exists(def.clip), `{def.id}: movimento existe`)
		end
		for _, def in EmoteData.List do
			for _, s in SAMPLES[def.clip] do
				local pose = EmotePose.at(def.clip, s.f / 60)
				for _, part in { "T", "H", "RA", "LA", "RL", "LL" } do
					local v = s[part]
					local want = CFrame.new(v[1], v[2], v[3], v[4], v[5], v[6], v[7])
					t.ok((pose[part].Position - want.Position).Magnitude < 0.03, `{def.clip} {part} no quadro {s.f}: posição`)
					t.ok(turn(pose[part], want) < 1.2, `{def.clip} {part} no quadro {s.f}: {turn(pose[part], want)} graus`)
				end
			end
			local a, b = EmotePose.at(def.clip, 0), EmotePose.at(def.clip, def.seconds - 1 / 600)
			for part, cf in a do
				t.ok((cf.Position - b[part].Position).Magnitude < 0.03 and turn(cf, b[part]) < 1.5, `{def.clip} {part}: sem tranco na volta`)
			end
		end
	end)

	t.test("nenhum quadro dá tranco e os pés não afundam", function()
		for _, def in EmoteData.List do
			local last = EmotePose.at(def.clip, 0)
			for f = 1, math.round(def.seconds * 60) do
				local pose = EmotePose.at(def.clip, f / 60)
				for part, cf in pose do
					t.ok(turn(cf, last[part]) < 32 and (cf.Position - last[part].Position).Magnitude < 0.5, `{def.clip} {part} pula no quadro {f}`)
				end
				last = pose
				if f % 5 == 0 then
					for _, part in { "RL", "LL" } do
						local low = math.huge
						for _, x in (if part == "RL" then { -1, 0 } else { 0, 1 }) do -- the block hangs from its outer top edge
							for _, z in { -0.5, 0.5 } do
								low = math.min(low, (pose[part] * Vector3.new(x, -2, z)).Y)
							end
						end
						t.ok(low > -3.35, `{def.clip} {part} afunda no quadro {f}: {low}`)
					end
				end
			end
		end
	end)

	t.test("quem pode dançar: dono, no chão, livre e devagar", function()
		local p = { ownedEmotes = { [ID] = true } }
		t.eq(EmoteService.check(p, ID, true, true, 0), true, "parado no chão")
		t.eq(EmoteService.check(p, ID, false, true, 0), false, "lutando, voando ou dirigindo")
		t.eq(EmoteService.check(p, ID, true, false, 0), false, "no ar")
		t.eq(EmoteService.check(p, ID, true, true, 16), false, "correndo")
		t.eq(EmoteService.check({ ownedEmotes = {} }, ID, true, true, 0), false, "não tem")
		for _, bad in { "x", "", 5, string.rep("a", 60), {} } :: { any } do
			t.eq(EmoteService.check(p, bad, true, true, 0), false, "id inválido")
		end
	end)

	t.test("perfil: emote grátis já vem na roleta, e perfil antigo ganha o dele", function()
		local free = EmoteData.freeIds()
		local new = Schema.migrate(nil, { "Flare" }, 0, free)
		t.eq(#new.emoteWheel, EmoteData.SLOTS, "lugares")
		t.eq(Schema.WHEEL_SLOTS, EmoteData.SLOTS, "mesmo número de lugares")
		t.eq(new.emoteWheel[1], ID, "no primeiro lugar")
		t.ok(new.ownedEmotes[ID], "é dele")
		t.eq(new.emoteWheel[2], "KontonBoogie", "e o segundo ao lado")
		local old = Schema.migrate({ version = 1, credits = 7 }, { "Flare" }, 0, free)
		t.eq(old.credits, 7, "créditos ficam")
		t.eq(old.emoteWheel[1], ID, "perfil antigo")
		local odd = Schema.migrate({ version = 1, ownedEmotes = { [ID] = true, KontonBoogie = true }, emoteWheel = { "", "Nope", ID, ID, 4 } }, { "Flare" }, 0, free)
		t.eq(EmoteData.pack(odd.emoteWheel), `,,{ID},,,,,`, "lixo e repetido saem")
		local empty = Schema.migrate({ version = 1, ownedEmotes = { [ID] = true, KontonBoogie = true }, emoteWheel = { "", "", "", "", "", "", "", "" } }, { "Flare" }, 0, free)
		t.eq(EmoteData.pack(empty.emoteWheel), ",,,,,,,", "quem tirou da roleta continua sem")
		local before = Schema.migrate({ version = 1, ownedEmotes = { [ID] = true }, emoteWheel = { ID, "", "", "", "", "", "", "" } }, { "Flare" }, 0, free)
		t.eq(EmoteData.pack(before.emoteWheel), `{ID},KontonBoogie,,,,,,`, "quem já jogava ganha o emote novo no lugar vazio")
		t.eq(EmoteData.unpack(`,{ID},zzz`)[2], ID, "lê a roleta")
		t.eq(EmoteData.unpack(nil)[1], "", "sem roleta")
	end)

	t.test("loja: pôr, tirar, repetir, cheia e o que não tem", function()
		local function profile(first: string): any
			return { credits = 0, ownedHeroes = {}, ownedSkins = {}, equippedHero = "", equippedSkins = {}, ownedEmotes = { [ID] = true }, emoteWheel = { first, "", "", "", "", "", "", "" } }
		end
		t.eq((ShopService.check(profile(""), false, "Equip", "Emote", ID)), true, "põe")
		t.eq((ShopService.check(profile(ID), true, "Equip", "Emote", ID)), false, "já está")
		t.eq((ShopService.check(profile(ID), true, "Equip", "EmoteOff", ID)), true, "tira")
		t.eq((ShopService.check(profile(""), false, "Equip", "EmoteOff", ID)), false, "não estava")
		t.eq((ShopService.check(profile(""), false, "Buy", "Emote", ID)), false, "grátis não se compra")
		t.eq((ShopService.check(profile(""), false, "Equip", "Emote", "Nope")), false, "id inválido")
		local full = profile("a")
		for i = 1, 8 do
			full.emoteWheel[i] = `x{i}`
		end
		t.eq((ShopService.check(full, false, "Equip", "Emote", ID)), false, "roleta cheia")
		t.eq(ShopService.snapshot(profile(ID)).emoteWheel[1], ID, "a loja recebe a roleta")
	end)

	t.test("música: acompanha a dança, cala no corte e volta no recomeço", function()
		local def = table.clone(EmoteData.ById[ID])
		def.soundSeconds = 29.6 -- a music shorter than its dance
		t.eq(EmoteSound.position(def, 10), 10, "no meio")
		t.eq(EmoteSound.position(def, 30), nil, "depois do corte")
		t.ok(math.abs(EmoteSound.position(def, 33) - 1.5) < 1e-6, "segunda volta")
		for _, each in EmoteData.List do
			t.ok(each.soundSeconds <= each.seconds, `{each.id}: não passa da dança`)
		end
		local konton = EmoteData.ById.KontonBoogie
		t.ok(math.abs(EmoteSound.position(konton, konton.seconds + 2) - 2) < 1e-6, "Konton Boogie: a música vira junto")
		t.eq(EmoteSound.has(EmoteData.ById[ID]), true, "BirdBrain tem música")
		local sound = EmoteSound.new(EmoteData.ById[ID], Workspace.Terrain)
		t.ok(sound and string.find(sound.SoundId, "%d+"), "e o som dela é feito")
		if sound then
			sound:Destroy()
		end
		local none = table.clone(EmoteData.ById[ID])
		none.sound = "Nenhuma"
		t.eq(EmoteSound.has(none), false, "sem música, a loja não diz que tem")
		t.eq(EmoteSound.new(none, Workspace.Terrain), nil, "e dança muda")
	end)

	t.test("no corpo do jogo: dança parado, para de dançar ao correr", function()
		local rig = CharacterBuilder.rig("EmoteLab")
		local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
		root.Anchored = true
		root.CFrame = CFrame.new(0, 900, 4000)
		rig.Parent = Workspace
		local ok, err = pcall(function()
			t.ok(RigAnimator.track(rig), "acompanha")
			local entry = RigAnimator.tracked()[rig]
			local clock = Workspace:GetServerTimeNow()
			rig:SetAttribute("EmoteAt", clock)
			rig:SetAttribute("Emote", ID)
			for i = 1, 60 do
				RigAnimator.step(1 / 60, root.Position, clock + 5 + i / 60)
			end
			t.ok(string.sub(entry.top, 1, 5) == "emote", `camada {entry.top}`)
			rig:SetAttribute("Emote", nil)
			for i = 1, 60 do
				RigAnimator.step(1 / 60, root.Position, clock + 6 + i / 60)
			end
			t.ok(string.sub(entry.top, 1, 5) ~= "emote", "larga a dança")
			RigAnimator.untrack(rig)
		end)
		rig:Destroy()
		if not ok then
			error(err, 0)
		end
	end)

	t.test("boneco da loja: assume a pose com a roupa junto", function()
		for id, hero in HeroData do
			local def = EmoteData.List[if id == "Flare" then 1 else 2]
			local rig = RigPreview.build(hero.palette, CFrame.identity, nil, false, hero.rig)
			local torso = rig:FindFirstChild("Torso") :: BasePart
			local pieces = {}
			for _, d in rig:GetChildren() do
				local weld = d:IsA("BasePart") and d:GetAttribute("Costume") and d:FindFirstChildWhichIsA("Weld") or nil
				if weld and weld.Part1 and weld.Part0 then
					pieces[d] = weld
				end
			end
			local posed = RigPreview.poser(rig, CFrame.identity)
			local pose = EmotePose.at(def.clip, def.still)
			posed.set(pose)
			local want = CFrame.new(0, 3, 0) * pose.T
			t.ok((torso.Position - want.Position).Magnitude < 0.05 and turn(torso.CFrame, want) < 1, `{id}: tronco`)
			for piece, weld in pieces do
				local gap = (weld.Part0.CFrame * weld.C0):ToObjectSpace(weld.Part1.CFrame * weld.C1)
				t.ok(gap.Position.Magnitude < 0.01, `{id}: {piece.Name} solta do corpo`)
			end
			rig:Destroy()
		end
	end)

	t.test("telas e ligações: roleta, botão, serviço e remoto", function()
		local wheel = StarterGui:FindFirstChild("EmoteWheel")
		for i = 1, EmoteData.SLOTS do
			local slot = wheel and wheel:FindFirstChild(`Slot{i}`, true)
			t.ok(slot and slot:FindFirstChild("SlotView") and slot:FindFirstChild("SlotName") and slot:FindFirstChild("SlotEmpty"), `lugar {i}`)
		end
		t.eq(wheel.Enabled, false, "roleta fechada")
		t.eq(t.fresh(Shared.Util.Net).Remotes.Emote, "C2S", "remoto")
		t.ok(string.find((ServerScriptService:FindFirstChild("Main") :: any).Source, '"EmoteService"', 1, true), "Main inicia")
		t.ok(string.find((StarterPlayer.StarterPlayerScripts:FindFirstChild("ClientMain") :: any).Source, '"EmoteController"', 1, true), "ClientMain inicia")
	end)
end
