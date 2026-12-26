--!strict
-- The emote "Edit" (a film with its own camera, sets, hearts and cloth): the script against the page it came from
-- (docs/animacoes/edit.js), every set and every shot built for real, what is left behind, and the light given back.
-- Edit mode only.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

-- forty moments of the page: camera { a, up, d, roll, pan, point }, blur, the next picture, what is in the hands, the
-- hearts (how many, and a sum over all of them) and one point of the cloth
local MOMENTS: { any } = {
	{ t = 0.013, shot = 1, cam = { 0, 3, 3.2854, 0, 0, 0, 3.35, -1.7 }, blur = { 0, 0 }, next = nil, w = 0, props = "", bits = 80, sum = 1247.4 },
	{ t = 0.3334, shot = 1, cam = { 0, 3, 1.4604, 0, 0, 0, 3.35, -1.7 }, blur = { -0.4866, 0 }, next = nil, w = 0, props = "", bits = 80, sum = 1247.4 },
	{ t = 0.6538, shot = 2, cam = { 8.6111, 1, 8.3063, -1.7153, 0, 0, 3.35, 0 }, blur = { 0, 0 }, next = nil, w = 0, props = "", bits = 56, sum = 405.3096 },
	{ t = 0.9743, shot = 2, cam = { 11.4118, 1, 7.9912, 0.7353, 0, 0, 3.35, 0 }, blur = { 0, 0 }, next = "window", w = 0.0005, props = "", bits = 106, sum = 571.413 },
	{ t = 1.2947, shot = 3, cam = { -3.7883, 1, 11.4942, 0, 0, 1.0577, 3.2053, 0 }, blur = { 0, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 1.6151, shot = 3, cam = { -0.9885, 1, 10.0261, 0, 0, 0.4977, 3.2753, 0 }, blur = { -0.0406, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 1.9355, shot = 4, cam = { 0, 0, 4.191, 0.9057, 0, 0, 4.2, 0 }, blur = { 0, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 2.2559, shot = 5, cam = { 3.6247, 2, 2.5662, 10.4584, 0, 0, 4.62, 0 }, blur = { -0.0747, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 2.5763, shot = 5, cam = { -2.675, 2, 2.2241, 12.5583, 0, 0, 4.62, 0 }, blur = { 0.0639, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 2.8967, shot = 6, cam = { 0, -3, 5.4793, -1.789, 0, 0, 4.1013, 0 }, blur = { 0.0465, 0 }, next = "rise", w = 0.0584, props = "", bits = 0, sum = 0 },
	{ t = 3.2172, shot = 7, cam = { 0, 1, 8.2735, 0, 0, 0, 3.35, 0 }, blur = { 0, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 3.5376, shot = 7, cam = { 0, 1, 5.6083, 0, 0, 0, 3.35, 0 }, blur = { -0.2307, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 3.858, shot = 8, cam = { 1.0415, 0, 4.3062, 0, 0, 0, 4.0653, 0 }, blur = { 0, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 4.1784, shot = 9, cam = { 0, 9, 5.3004, 0.7056, 0, 0, 3.5, -0.9 }, blur = { 0, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 4.4988, shot = 10, cam = { 7.2111, 1, 6.5703, -0.1583, 0, -0.35, 3.85, -0.7 }, blur = { -0.0821, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 4.8193, shot = 10, cam = { 10.0118, 1, 4.9482, -2.2589, 0, -0.35, 3.85, -0.7 }, blur = { 0, 0 }, next = "sides", w = 0.6424, props = "", bits = 6, sum = 107.6935 },
	{ t = 5.1397, shot = 11, cam = { -3.3766, 7, 12.8753, 1.0942, 0, 0, 3.2, 0 }, blur = { 0, 0 }, next = nil, w = 0, props = "bass0", bits = 6, sum = 116.5233 },
	{ t = 5.4601, shot = 12, cam = { -4.7769, 0, 4.8874, 1.2356, 0, 0, 4.2, -0.3 }, blur = { -0.097, 0 }, next = nil, w = 0, props = "mic0", bits = 0, sum = 0 },
	{ t = 5.7805, shot = 12, cam = { 0.8228, 0, 3.6736, -2.2642, 8.8235, 0, 4.2, -0.3 }, blur = { 0, 9.3903 }, next = nil, w = 0, props = "mic0", bits = 0, sum = 0, cloth = Vector3.new(-0.4379, 4.7461, 0.9856) },
	{ t = 6.1009, shot = 13, cam = { 76.2112, -4, 10.8472, 0, -0.0007, 0, 4.2, 2.8 }, blur = { 0, 0.0285 }, next = nil, w = 0, props = "", bits = 0, sum = 0, cloth = Vector3.new(0.6158, 6.347, 8.02) },
	{ t = 6.4213, shot = 14, cam = { 56.0222, 0, 5.2485, 0, 0, 0, 4.4, 0.4 }, blur = { -0.0555, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0, cloth = Vector3.new(0.4349, 6.3068, 8.02) },
	{ t = 6.7417, shot = 14, cam = { 61.6219, 0, 4.5236, 0, 25.0154, 0, 4.4, 0.4 }, blur = { 0, 15.3893 }, next = nil, w = 0, props = "", bits = 0, sum = 0, cloth = Vector3.new(-0.2288, 6.1726, 8.02) },
	{ t = 7.0622, shot = 15, cam = { 90.7766, 1, 6.2529, 0, 0, 0, 4.7, 1.6 }, blur = { 0, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0, cloth = Vector3.new(0.603, 7.0171, 6.3938) },
	{ t = 7.3826, shot = 16, cam = { -63.1769, -7, 7.437, 0, 0, 0, 4.6, -1.7 }, blur = { -0.0241, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0, cloth = Vector3.new(-0.3041, 6.2547, -4.2603) },
	{ t = 7.703, shot = 17, cam = { -45.6829, 1, 5.5059, 0, 0, 0.4, 4, -0.7 }, blur = { 0.0957, 0 }, next = nil, w = 0, props = "", bits = 5, sum = 66.6105 },
	{ t = 8.0234, shot = 17, cam = { -41.4831, 1, 6.3056, 0, 0, 0.4, 4, -0.7 }, blur = { -0.0333, 0 }, next = nil, w = 0, props = "", bits = 5, sum = 70.0464 },
	{ t = 8.3438, shot = 18, cam = { -23.7361, 0, 3.7329, 3.3583, 0, 0, 4.15, -0.7 }, blur = { 0, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 8.6643, shot = 19, cam = { 73.3882, 1, 11.5082, 0, 0, 0, 3, 4.3553 }, blur = { 0, 0 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 8.9847, shot = 19, cam = { 70.5883, 1, 11.0882, 0, -8.368, 0, 3, 3.2353 }, blur = { 0, -8.9008 }, next = nil, w = 0, props = "", bits = 0, sum = 0 },
	{ t = 9.3051, shot = 20, cam = { 41.5769, 0, 3.9683, 1.1058, 0.0007, 0, 4.3, -0.2 }, blur = { 0, -0.0269 }, next = "window", w = 0.0587, props = "", bits = 0, sum = 0 },
	{ t = 9.6255, shot = 21, cam = { 5, 1, 7.2483, 0, 0, 1.3, 3.75, 0 }, blur = { 0, 0 }, next = nil, w = 0, props = "berry0", bits = 0, sum = 0 },
	{ t = 9.9459, shot = 22, cam = { 2, 1, 6.3283, 0, 0, 1, 3.7, 0 }, blur = { 0, 0 }, next = nil, w = 0, props = "berry0", bits = 0, sum = 0 },
	{ t = 10.2663, shot = 24, cam = { 4, 1, 6.6778, 0, 0, -0.9, 3.7, 0 }, blur = { 0, 0 }, next = nil, w = 0, props = "berry0", bits = 0, sum = 0 },
	{ t = 10.5868, shot = 25, cam = { 1.2941, 1, 7.5085, 0, 0, -0.2, 3.6, 0 }, blur = { -0.0221, 0 }, next = nil, w = 0, props = "berry0", bits = 0, sum = 0 },
	{ t = 10.9072, shot = 26, cam = { 2, 0, 5.7147, 0, 0, -0.1, 4.25, 0 }, blur = { -0.1071, 0 }, next = nil, w = 0, props = "star0", bits = 0, sum = 0 },
	{ t = 11.2276, shot = 27, cam = { 0, 0, 3.8241, -2, 0, -0.1, 4.3, 0 }, blur = { 0, 0 }, next = nil, w = 0, props = "star1", bits = 0, sum = 0 },
	{ t = 11.548, shot = 28, cam = { -4, 0, 4.0189, 2, 0, -0.1, 4.25, 0 }, blur = { 0, 0 }, next = nil, w = 0, props = "star2", bits = 0, sum = 0 },
	{ t = 11.8684, shot = 30, cam = { 2.5416, 1, 5.1593, 1.6944, 0, -0.2, 4.2, 0 }, blur = { -0.0673, 0 }, next = nil, w = 0, props = "star0", bits = 0, sum = 0 },
	{ t = 12.1888, shot = 30, cam = { 0.4417, 1, 4.5552, 0.2944, 0, -0.2, 4.2, 0 }, blur = { 0.0641, 0 }, next = nil, w = 0, props = "star0", bits = 3, sum = 43.8301 },
	{ t = 12.5092, shot = 31, cam = { 0, 1.2821, 5.4188, 0, 0, 0, 3.6077, -0.7265 }, blur = { -0.0588, 0 }, next = nil, w = 0, props = "", bits = 16, sum = 326.343 },
}

-- the poses of the others in the film (tools/export_dance.mjs)
local CAST: { [string]: { any } } = {
	edit_stand = {
		{ f = 0, T = { 0, 0, 0, 0, 0, 0, 1 }, H = { 0, 1, 0, 0, 0, 0, 1 }, RA = { 1.0799, 0.4125, -0.0247, 0.0252, 0.0019, 0.0762, 0.9968 }, LA = { -1.0799, 0.4125, -0.0247, 0.0252, -0.0019, -0.0762, 0.9968 }, RL = { 0.9995, -1.0016, 0, 0, 0, -0.02, 0.9998 }, LL = { -0.9995, -1.0016, 0, 0, 0, 0.02, 0.9998 } },
		{ f = 326, T = { 0, 0, 0, 0, 0, 0, 1 }, H = { 0, 1, 0, 0, 0, 0, 1 }, RA = { 1.0799, 0.4125, -0.0247, 0.0252, 0.0019, 0.0762, 0.9968 }, LA = { -1.0799, 0.4125, -0.0247, 0.0252, -0.0019, -0.0762, 0.9968 }, RL = { 0.9995, -1.0016, 0, 0, 0, -0.02, 0.9998 }, LL = { -0.9995, -1.0016, 0, 0, 0, 0.02, 0.9998 } },
	},
	edit_hands = {
		{ f = 0, T = { 0, 0, 0, 0, 0, 0, 1 }, H = { 0, 1, 0, -0.0436, 0, 0, 0.999 }, RA = { 1.459, 0.4205, -0.639, 0.1597, -0.2191, -0.7778, 0.567 }, LA = { -1.459, 0.4205, -0.639, 0.1597, 0.2191, 0.7778, 0.567 }, RL = { 0.9995, -1.0016, 0, 0, 0, -0.02, 0.9998 }, LL = { -0.9995, -1.0016, 0, 0, 0, 0.02, 0.9998 } },
		{ f = 326, T = { 0, 0, 0, 0, 0, 0, 1 }, H = { 0, 1, 0, -0.0436, 0, 0, 0.999 }, RA = { 1.459, 0.4205, -0.639, 0.1597, -0.2191, -0.7778, 0.567 }, LA = { -1.459, 0.4205, -0.639, 0.1597, 0.2191, 0.7778, 0.567 }, RL = { 0.9995, -1.0016, 0, 0, 0, -0.02, 0.9998 }, LL = { -0.9995, -1.0016, 0, 0, 0, 0.02, 0.9998 } },
	},
	edit_guitar = {
		{ f = 0, T = { 0.1691, -0.0124, -0.0097, -0.0024, 0.0697, -0.0348, 0.997 }, H = { 0, 1, 0, 0.0349, 0, 0, 0.9994 }, RA = { 1.4896, 0.3391, -0.5724, 0.2299, -0.2217, -0.6578, 0.6821 }, LA = { -2.1903, -0.246, -0.5071, -0.1205, 0.3155, 0.8793, -0.3359 }, RL = { 1.0978, -0.979, -0.0357, 0.0288, 0, -0.0335, 0.999 }, LL = { -0.8985, -0.9303, 0.0357, 0.0463, 0, -0.0166, 0.9988 } },
		{ f = 326, T = { -0.1661, -0.0425, -0.0549, -0.0263, -0.034, 0.034, 0.9985 }, H = { 0, 1, 0, 0.0242, 0, 0, 0.9997 }, RA = { 1.4663, 0.3175, -0.5755, 0.2314, -0.2153, -0.6453, 0.6955 }, LA = { -2.1903, -0.246, -0.5071, -0.1205, 0.3155, 0.8793, -0.3359 }, RL = { 0.8984, -0.9327, 0.0208, 0.0426, 0, 0.0166, 0.999 }, LL = { -1.1006, -0.9756, -0.0166, 0.0337, 0, 0.0342, 0.9988 } },
	},
	edit_drums = {
		{ f = 0, T = { 0.0182, -0.4555, -0.1029, -0.0521, -0.087, -0.0046, 0.9948 }, H = { 0, 1, 0, 0.0174, 0.0008, -0.0436, 0.9989 }, RA = { 1.959, 0.4759, -0.744, -0.1014, 0.3723, 0.8901, -0.2424 }, LA = { -1.0264, -0.1, -0.7292, 0.6882, -0.1625, 0.1625, 0.6882 }, RL = { 0.9767, -0.9374, 0.1489, 0.2689, 0, 0.0547, 0.9616 }, LL = { -0.9714, -0.9115, 0.0755, 0.2486, 0, -0.0557, 0.967 } },
		{ f = 326, T = { 0.0066, -0.4555, -0.1043, -0.0523, -0.0313, -0.0016, 0.9981 }, H = { 0, 1, 0, 0.0091, -0.0004, 0.0436, 0.999 }, RA = { 1.954, 0.4046, -0.7985, -0.0662, 0.4209, 0.8738, -0.2345 }, LA = { -1.0219, -0.1005, -0.7001, 0.7251, -0.1756, 0.1281, 0.6535 }, RL = { 0.9768, -0.9296, 0.126, 0.2625, 0, 0.0545, 0.9634 }, LL = { -0.975, -0.9202, 0.0995, 0.2552, 0, -0.0549, 0.9653 } },
	},
	edit_keys = {
		{ f = 0, T = { 0.0988, -0.0652, -0.1724, -0.087, 0.0608, 0.0053, 0.9943 }, H = { 0, 1, 0, 0, 0.0523, 0, 0.9986 }, RA = { 0.8361, -0.2515, -0.7879, 0.7846, 0.0965, -0.0748, 0.6078 }, LA = { -0.807, -0.3401, -0.7577, 0.7172, -0.1298, 0.122, 0.6737 }, RL = { 1.1205, -1.0028, -0.0307, -0.0078, 0, -0.0508, 0.9987 }, LL = { -0.8779, -0.9719, 0.0314, 0.0078, 0, -0.0105, 0.9999 } },
		{ f = 326, T = { -0.0988, -0.0652, -0.1724, -0.087, -0.0608, -0.0053, 0.9943 }, H = { 0, 1, 0, -0.0059, -0.0523, -0.0003, 0.9986 }, RA = { 0.8319, -0.2643, -0.7821, 0.776, 0.1012, -0.0813, 0.6173 }, LA = { -0.8108, -0.3287, -0.7601, 0.7269, -0.1254, 0.1156, 0.6652 }, RL = { 0.8779, -0.9719, 0.0314, 0.0078, 0, 0.0105, 0.9999 }, LL = { -1.1205, -1.0028, -0.0307, -0.0078, 0, 0.0508, 0.9987 } },
	},
}

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local EmoteData = t.fresh(Shared.Config.EmoteData)
	local AssetIds = t.fresh(Shared.Config.AssetIds)
	local EmotePose = t.fresh(Shared.Combat.EmotePose)
	local EmoteSound = t.fresh(Shared.Lobby.EmoteSound)
	local EditScript = t.fresh(Shared.Lobby.EditScript)
	local EditParts = t.fresh(Shared.Lobby.EditParts)
	local EditSets = t.fresh(Shared.Lobby.EditSets)
	local EditKit = t.fresh(Shared.Lobby.EditKit)
	local EditLight = t.fresh(Shared.Lobby.EditLight)
	local EditStage = t.fresh(Shared.Lobby.EditStage)
	local CharacterBuilder = t.fresh(Shared.Character.CharacterBuilder)
	local def = EmoteData.ById.Edit
	local SHOTS = EditScript.SHOTS
	local LENGTH: number = EditScript.SECONDS
	local PLAIN = { tall = 1, back = 0, low = 0 }

	local function near(a: number, b: number, by: number): boolean
		return math.abs(a - b) <= by
	end

	local function parts(root: Instance): number
		local n = 0
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
			end
		end
		return n
	end

	t.test("roteiro no jogo = roteiro da página, em quarenta momentos", function()
		t.ok(near(def.seconds, LENGTH, 1e-3), "o emote dura o filme")
		local bits = {}
		for _, m in MOMENTS do
			local p = EditScript.picture(m.t)
			t.eq(p.shot, m.shot, `{m.t}: tomada`)
			local c = EditScript.place(p.shot, m.t)
			for k, v in { c.a, c.up, c.d, c.roll, c.pan, c.p.X, c.p.Y, c.p.Z } do
				t.ok(near(v, m.cam[k], 0.02), `{m.t}: câmera, número {k}: {v} e não {m.cam[k]}`)
			end
			t.ok(near(p.zoom, m.blur[1], 0.02) and near(p.pan, m.blur[2], 0.02), `{m.t}: borrão`)
			t.eq(if p.next then p.next.kind else nil, m.next, `{m.t}: a próxima cena`)
			t.ok(near(if p.next then p.next.w else 0, m.w, 0.005), `{m.t}: quanto dela já entrou`)
			local held = {}
			for _, x in EditScript.props(m.t) do
				table.insert(held, `{x.name}{x.kind}`)
			end
			t.eq(table.concat(held, ","), m.props, `{m.t}: nas mãos`)
			local n, sum = 0, 0
			for i = 1, EditScript.bits(m.t, bits, 1) do
				local b = bits[i]
				if b.size > 0.01 then
					n += 1
					sum += b.x + 2 * b.y + 3 * b.z + 5 * b.size + b.turn / 10
				end
			end
			t.eq(n, m.bits, `{m.t}: corações`)
			t.ok(near(sum, m.sum, 0.5), `{m.t}: lugar dos corações, {sum} e não {m.sum}`)
			local cloth = EditScript.cloth(m.t)
			t.eq(cloth ~= nil, m.cloth ~= nil, `{m.t}: pano`)
			if cloth and m.cloth then
				local q = EditScript.clothPoint(cloth, 0.6, 0.3, m.t, Vector3.new(1, 5, 0.2), Vector3.new(-1, 4.6, 0.1))
				t.ok((q - m.cloth).Magnitude < 0.03, `{m.t}: ponto do pano`)
			end
		end
	end)

	t.test("os outros do filme: poses da página", function()
		for clip, rows in CAST do
			for _, s in rows do
				local pose = EmotePose.at(clip, s.f / 60)
				for _, part in { "T", "H", "RA", "LA", "RL", "LL" } do
					local v = s[part]
					local want = CFrame.new(v[1], v[2], v[3], v[4], v[5], v[6], v[7])
					local _, angle = (pose[part].Rotation:Inverse() * want.Rotation):ToAxisAngle()
					t.ok((pose[part].Position - want.Position).Magnitude < 0.03 and math.min(angle, 2 * math.pi - angle) < 0.03, `{clip} {part} no quadro {s.f}`)
				end
			end
		end
	end)

	t.test("câmera: sempre um número, perto do boneco e sem pulo no meio da tomada", function()
		for _, aspect in { 16 / 9, 2.16, 4 / 3, 0.5 } do -- computer, phone lying, tablet, phone standing
			for _, calm in { false, true } do
				local last: CFrame, was, lastFov = CFrame.identity, 0, 0
				for f = 0, math.floor(LENGTH * 60) do
					local at = f / 60
					local i = EditScript.picture(at).shot
					local cf, fov = EditStage.camera(i, at, aspect, PLAIN, calm)
					local p = cf.Position
					t.ok(p == p and p.Magnitude < 60 and fov > 10 and fov < 100, `{at}: {p}, {fov}`)
					if i == was and aspect > 1 then
						t.ok((p - last.Position).Magnitude < 6, `{at}: a câmera pula {(p - last.Position).Magnitude}`)
						t.ok(math.abs(fov - lastFov) < 12, `{at}: a lente pula`)
					end
					last, was, lastFov = cf, i, fov
				end
			end
		end
	end)

	t.test("cenários: todos montam, leves e parados", function()
		local used: { [string]: boolean } = {}
		for i, s in SHOTS do
			t.ok(EditSets[s.set] ~= nil, `tomada {i}: cenário {s.set}`)
			used[s.set] = true
		end
		for name, set in EditSets do
			t.ok(used[name], `{name} aparece em alguma tomada`)
			local piece = EditParts.new(name, 1, false)
			local live = set.build(piece)
			local holder = Instance.new("Folder")
			piece:show(holder)
			if live then
				live.step(1, 0.5)
				live.piece:show(holder)
			end
			local n = parts(holder)
			t.ok(n > 3 and n <= 320, `{name}: {n} peças`)
			for _, d in holder:GetDescendants() do
				if d:IsA("BasePart") then
					t.ok(d.Anchored and not d.CanCollide and not d.CanQuery and not d.CanTouch, `{name}: {d.Name} não atrapalha ninguém`)
					t.ok(d.Material == Enum.Material.SmoothPlastic or d.Material == Enum.Material.Plastic, `{name}: {d.Material}`)
				end
				t.ok(not d:IsA("ParticleEmitter") and not d:IsA("LuaSourceContainer"), `{name}: {d.ClassName}`)
			end
			piece:destroy()
			if live then
				live.piece:destroy()
			end
			holder:Destroy()
		end
	end)

	t.test("palco: as cenas todas passam, com a roupa de quem dança, e nada fica para trás", function()
		EditLight.giveBack()
		local names = { "ClockTime", "Brightness", "ExposureCompensation", "GeographicLatitude", "Ambient", "OutdoorAmbient", "ColorShift_Top", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ShadowSoftness" }
		local before: { [string]: any } = {}
		for _, n in names do
			before[n] = (Lighting :: any)[n]
		end
		local children = #Workspace:GetChildren()
		local holder = Instance.new("Folder")
		holder.Name = "EditLab"
		holder.Parent = Workspace
		local frame = Instance.new("ViewportFrame")
		local dressed = 0
		local ok, err = pcall(function()
			local stage = EditStage.new(holder, function(rig)
				dressed += 1
				CharacterBuilder.wear(rig, ReplicatedStorage.HeroRigs.Flare)
			end, "Flare", 1, frame)
			while stage.work() do
			end
			t.ok(dressed >= 1, "o boneco veste a roupa do jogador")
			local most = 0
			for i, s in SHOTS do
				local stop = if SHOTS[i + 1] then SHOTS[i + 1].t else LENGTH
				for _, k in { 0.02, 0.5, 0.97 } do
					local at = s.t + (stop - s.t) * k
					local look = stage.show(at, 16 / 9, false)
					t.ok(look.cf.Position == look.cf.Position and look.dark >= 0 and look.dark <= 1 and look.blur >= 0, `tomada {i}`)
					local far = (look.cf.Position - EditStage.SITE.Position).Magnitude
					t.ok(far < 80, `tomada {i}: câmera a {far} do palco`)
					if look.next and look.next.kind ~= "sides" then
						local dark = stage.draw(frame, look.next.shot, 16 / 9)
						t.ok(dark >= 0 and dark <= 1 and parts(frame) > 20, `tomada {i}: a próxima cena está pronta`)
						t.ok(frame.CurrentCamera ~= nil, "com câmera")
					end
				end
				most = math.max(most, parts(holder))
			end
			t.ok(most <= 1100, `no máximo {most} peças no mundo`)
			for _, d in holder:GetDescendants() do
				if d:IsA("BasePart") then
					t.ok(d.Anchored and not d.CanCollide and not d.CanQuery, `{d:GetFullName()} preso e sem colisão`)
				end
			end
			stage.destroy()
			t.eq(#holder:GetChildren(), 0, "o mundo fica limpo")
			t.eq(parts(frame), 0, "o quadro da próxima cena também")
		end)
		holder:Destroy()
		frame:Destroy()
		EditLight.giveBack()
		if not ok then
			error(err, 0)
		end
		t.eq(#Workspace:GetChildren(), children, "nada solto no mapa")
		for _, n in names do
			local now = (Lighting :: any)[n]
			local same = if type(now) == "number" then near(now, before[n], 1e-3) else now == before[n]
			t.ok(same, `luz devolvida: {n} era {before[n]}, ficou {now}`)
		end
	end)

	t.test("quem está em volta vê os objetos e os corações, e eles somem", function()
		local rig = CharacterBuilder.rig("EditLab")
		local holder = Instance.new("Folder")
		rig.Parent = holder
		local kit = EditKit.new(holder, 0.5) -- what EditController uses on the best graphics
		local base = parts(holder)
		local floor = CFrame.new(0, 900, 4000)
		local most = 0
		for f = 0, math.floor(LENGTH * 30) do
			kit.step({ model = rig, scale = 1, forward = 0 }, f / 30, floor, 0)
			most = math.max(most, parts(holder) - base)
		end
		t.ok(most > 0 and most <= 400, `{most} peças`)
		kit.destroy()
		t.eq(#holder:GetChildren(), 1, "só sobra o boneco")
		holder:Destroy()
	end)

	t.test("música: na velocidade do vídeo e no compasso da volta", function()
		t.ok(string.find(AssetIds.Sounds[def.sound], "^rbxassetid://%d+$") ~= nil, "o áudio do vídeo")
		t.eq(def.price, 0, "grátis")
		t.ok(near(EmoteSound.position(def, 5), 5 * def.soundSpeed, 1e-6), "no meio")
		t.ok(near(EmoteSound.position(def, LENGTH + 2), 2 * def.soundSpeed, 0.01), "na segunda volta")
		local sound = EmoteSound.new(def, Workspace.Terrain)
		t.ok(sound and near(sound.PlaybackSpeed, def.soundSpeed, 1e-4), "velocidade")
		if sound then
			sound:Destroy()
		end
	end)

	t.test("lente: o próximo quadro, as portas e os cantos; ligada no início do jogo", function()
		local Controllers = StarterPlayer.StarterPlayerScripts.Controllers
		local EditController = t.fresh(Controllers.EditController)
		local gui = Instance.new("ScreenGui")
		local layers = EditController.layers(gui, true)
		local drawn = 0
		local function draw(): number
			drawn += 1
			return 0.5
		end
		local function look(kind: string?, w: number): any
			return { cf = CFrame.identity, fov = 40, dark = 0.3, blur = 0, next = if kind then { shot = 2, kind = kind, w = w } else nil }
		end
		layers.set(look("window", 0.5), draw, 16 / 9)
		t.ok(layers.view.Visible and drawn == 1, "janela aberta")
		layers.set(look("sides", 0.5), draw, 16 / 9)
		t.ok(not layers.view.Visible and drawn == 1, "portas no lugar da janela")
		local doors = 0
		for _, d in gui:GetDescendants() do
			doors += if d.Name == "Door" and (d :: Frame).Visible then 1 else 0
		end
		t.eq(doors, 2, "duas portas")
		layers.set(look(nil, 0), draw, 16 / 9)
		t.ok(not layers.view.Visible, "só a cena")
		gui:Destroy()
		local light = Instance.new("ScreenGui")
		t.eq(EditController.layers(light, false).view, nil, "gráficos no baixo: corte seco, sem segunda cena")
		light:Destroy()
		local Cover = t.fresh(Shared.Ui.Cover)
		Cover.set("edit", true)
		t.ok(Cover.on() and not Cover.on("edit"), "só o emote na tela")
		Cover.set("train", true)
		t.ok(Cover.on("edit"), "o trem chegou: o emote larga a câmera")
		Cover.set("edit", false)
		Cover.set("train", false)
		t.ok(not Cover.on(), "tela livre")
		t.eq(EditController.rigOf(CharacterBuilder.rig("Sem roupa")), nil, "corpo comum")
		t.ok(string.find((StarterPlayer.StarterPlayerScripts:FindFirstChild("ClientMain") :: any).Source, '"EditController"', 1, true), "ClientMain inicia")
	end)
end
