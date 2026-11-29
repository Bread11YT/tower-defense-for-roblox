-- Script (обычный Script, не ModuleScript)
-- Куда положить: ServerScriptService
-- Название скрипта: TowerService
-- (ЗАМЕНИТЕ старый код целиком)

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local EnemyService = require(ServerScriptService:WaitForChild("EnemyService"))
local Effects = require(ServerScriptService:WaitForChild("Effects"))

local padsFolder = workspace:WaitForChild("TowerPads")

-- Киберпанк: площадки светятся неоном
for _, pad in ipairs(padsFolder:GetChildren()) do
	if pad:IsA("BasePart") then
		pad.Material = Enum.Material.Neon
		pad.Color = Color3.fromRGB(0, 140, 160)
	end
end

local towersFolder = Instance.new("Folder")
towersFolder.Name = "Towers"
towersFolder.Parent = workspace

-- Внешний вид стволов и лучей для каждого типа башни
local BARREL_SIZE = {
	Basic = Vector3.new(0.5, 0.5, 2.4),
	Sniper = Vector3.new(0.35, 0.35, 3.8),
	Frost = Vector3.new(1, 1, 1.8),
	Tesla = Vector3.new(0.3, 0.3, 1.6),
	Rocket = Vector3.new(1.7, 1.5, 2.2),
	Laser = Vector3.new(0.4, 0.4, 3.2),
	Miner = Vector3.new(0.2, 0.2, 0.2), -- ствол невидим: майнер не стреляет
}
local BEAM_THICKNESS = {
	Basic = 0.2,
	Sniper = 0.45,
	Frost = 0.35,
}

-- RemoteEvent'ы для общения с клиентом (создаём из кода)
local remotes = Instance.new("Folder")
remotes.Name = "TowerRemotes"

local function makeRemote(name)
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotes
	return remote
end

local placeRemote = makeRemote("Place")
local upgradeRemote = makeRemote("Upgrade")
local sellRemote = makeRemote("Sell")
local notifyRemote = makeRemote("Notify")
remotes.Parent = ReplicatedStorage

local towers = {} -- towers[площадка] = данные башни

local function getMoney()
	return workspace:GetAttribute("Money") or 0
end

local function setMoney(value)
	workspace:SetAttribute("Money", value)
end

local function notify(player, text)
	notifyRemote:FireClient(player, text)
end

local function isValidPad(pad)
	return typeof(pad) == "Instance" and pad:IsA("BasePart") and pad.Parent == padsFolder
end

-- Ссылка с детали башни на её площадку (клиент по ней понимает, на какую башню кликнули)
local function addPadRef(part, pad)
	local ref = Instance.new("ObjectValue")
	ref.Name = "Pad"
	ref.Value = pad
	ref.Parent = part
end

-- Данные башни для интерфейса хранятся в атрибутах площадки
local function syncPad(pad, tower)
	pad:SetAttribute("TowerType", tower and tower.Type or nil)
	pad:SetAttribute("TowerLevel", tower and tower.Level or nil)
	pad:SetAttribute("Invested", tower and tower.Invested or nil)
end

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- ставит цилиндр вертикально
local DARK = Color3.fromRGB(20, 18, 40)

-- Повернуть ствол в сторону direction (вместе с деталями, которые едут за стволом)
local function updateBarrel(tower, direction)
	tower.AimDir = direction
	local headPos = tower.Head.Position
	local offset = tower.BarrelLength / 2 + tower.Head.Size.X * 0.25
	local aim = CFrame.lookAt(headPos, headPos + direction)
	local barrelCFrame = aim * CFrame.new(0, 0, -offset)
	tower.Barrel.CFrame = barrelCFrame
	for _, d in ipairs(tower.Deco) do
		d.Part.CFrame = barrelCFrame * d.Offset
	end
end

-- Внешний вид зависит от уровня: крупнее парящая голова и больше светящихся колец на корпусе
local function applyLevelVisuals(tower)
	local scale = 1 + 0.15 * (tower.Level - 1)
	local headSize = 2.2 * scale
	tower.Head.Size = Vector3.new(headSize, headSize, headSize)
	tower.HeadBase = tower.Body.Position + Vector3.new(0, 2.6 + headSize / 2, 0)
	tower.Head.Position = tower.HeadBase
	tower.Gui.StudsOffset = Vector3.new(0, headSize / 2 + 1.4, 0)
	tower.Label.Text = "LVL " .. tower.Level

	-- ядро и кольца вокруг головы растут вместе с ней
	for _, f in ipairs(tower.Floaters) do
		if not f.Fixed then
			local d = headSize * f.K
			f.Part.Size = f.Flat and Vector3.new(0.15, d, d) or Vector3.new(d, d, d)
		end
	end

	-- по одному кольцу на корпусе на каждый уровень
	while #tower.Rings < tower.Level do
		local i = #tower.Rings + 1
		local ring = tower.Make(
			"Ring" .. i,
			Enum.PartType.Cylinder,
			Vector3.new(0.3, 3.45, 3.45),
			tower.Color,
			Enum.Material.Neon
		)
		ring.CFrame = CFrame.new(tower.Body.Position + Vector3.new(0, -2 + 0.9 * i, 0)) * UPRIGHT
		table.insert(tower.Rings, ring)
	end

	updateBarrel(tower, tower.AimDir)
end

local function createTower(pad, typeName)
	local base = Config.Towers[typeName]
	local color = base.Color
	local padTop = pad.Position + Vector3.new(0, pad.Size.Y / 2, 0)
	local parts = {}

	-- создаёт деталь башни (закреплённую, без столкновений, со ссылкой на площадку)
	local function make(name, shape, size, partColor, material)
		local part = Instance.new("Part")
		part.Name = name
		part.Shape = shape
		part.Size = size
		part.Color = partColor
		part.Material = material or Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.Parent = towersFolder
		addPadRef(part, pad)
		table.insert(parts, part)
		return part
	end

	-- основание с неоновым ободком
	local baseDisc = make(
		"Base",
		Enum.PartType.Cylinder,
		Vector3.new(0.6, 4.6, 4.6),
		Color3.fromRGB(15, 12, 30),
		Enum.Material.Metal
	)
	baseDisc.CFrame = CFrame.new(padTop + Vector3.new(0, 0.3, 0)) * UPRIGHT

	local edge = make("BaseEdge", Enum.PartType.Cylinder, Vector3.new(0.15, 4.7, 4.7), color, Enum.Material.Neon)
	edge.CFrame = CFrame.new(padTop + Vector3.new(0, 0.62, 0)) * UPRIGHT

	-- корпус: тёмная колонна с четырьмя неоновыми полосами
	local body = make("Tower", Enum.PartType.Cylinder, Vector3.new(4, 3.2, 3.2), DARK, Enum.Material.Metal)
	body.CFrame = CFrame.new(padTop + Vector3.new(0, 2.6, 0)) * UPRIGHT

	for i = 0, 3 do
		local strip = make("Strip", Enum.PartType.Block, Vector3.new(0.3, 3.4, 0.12), color, Enum.Material.Neon)
		strip.CFrame = CFrame.new(body.Position)
			* CFrame.Angles(0, math.rad(90 * i + 45), 0)
			* CFrame.new(0, 0, -1.62)
	end

	-- энергетический столб между корпусом и парящей головой
	local pillar = make("Pillar", Enum.PartType.Cylinder, Vector3.new(1.1, 0.35, 0.35), color, Enum.Material.Neon)
	pillar.CFrame = CFrame.new(body.Position + Vector3.new(0, 2.55, 0)) * UPRIGHT

	-- парящая стеклянная голова (у снайпера и майнера - "алмаз")
	local isDiamond = typeName == "Sniper" or typeName == "Miner"
	local head = make(
		"Head",
		isDiamond and Enum.PartType.Block or Enum.PartType.Ball,
		Vector3.new(2.2, 2.2, 2.2),
		color:Lerp(DARK, 0.75),
		Enum.Material.Glass
	)
	head.Transparency = 0.35
	if isDiamond then
		head.CFrame = CFrame.Angles(math.rad(45), math.rad(45), 0)
	end

	-- неоновый ствол
	local barrelSize = BARREL_SIZE[typeName] or BARREL_SIZE.Basic
	local barrel = make("Barrel", Enum.PartType.Block, barrelSize, color, Enum.Material.Neon)

	-- Floaters: ядро и вращающиеся кольца вокруг головы. Deco: детали, едущие за стволом
	local floaters = {}
	local deco = {}

	-- Orbiters: детали, кружащие вокруг корпуса ("Body") или головы ("Head")
	local orbiters = {}
	local function addOrbiter(part, center, radius, speed, phase, y, localCFrame)
		table.insert(orbiters, {
			Part = part,
			Center = center,
			Radius = radius,
			Speed = speed,
			Phase = phase,
			Y = y,
			Local = localCFrame or CFrame.new(),
		})
		return part
	end

	local function addCore(k)
		local core = make("Core", Enum.PartType.Ball, Vector3.new(1, 1, 1), color, Enum.Material.Neon)
		table.insert(floaters, { Part = core, K = k, Flat = false, Tilt = CFrame.new(), Spin = 0 })
	end

	local function addHalo(k, tilt, spin)
		local halo = make("Halo", Enum.PartType.Cylinder, Vector3.new(0.15, 1, 1), color, Enum.Material.Neon)
		table.insert(floaters, { Part = halo, K = k, Flat = true, Tilt = tilt * UPRIGHT, Spin = spin })
	end

	local function addDeco(shape, size, offset, partColor, material)
		local part = make("Deco", shape, size, partColor, material)
		table.insert(deco, { Part = part, Offset = offset })
		return part
	end

	local len = barrelSize.Z
	local RING_ALONG_Z = CFrame.Angles(0, math.rad(90), 0) -- цилиндр вдоль ствола

	if typeName == "Basic" then
		-- Стрелок: ядро, одно кольцо, рельсы по бокам ствола и тёмный кожух
		addCore(0.55)
		addHalo(1.8, CFrame.new(), 2)
		-- два дрона-спутника кружат вокруг головы
		for i = 0, 1 do
			local drone = make("Drone", Enum.PartType.Block, Vector3.new(0.45, 0.45, 0.45), color, Enum.Material.Neon)
			addOrbiter(drone, "Head", 2.1, 3, math.rad(180 * i), 0, CFrame.Angles(math.rad(45), math.rad(45), 0))
		end
		for _, side in ipairs({ -1, 1 }) do
			addDeco(
				Enum.PartType.Block,
				Vector3.new(0.12, 0.12, len * 0.9),
				CFrame.new(side * 0.45, 0, 0),
				color,
				Enum.Material.Neon
			)
		end
		addDeco(
			Enum.PartType.Block,
			Vector3.new(0.9, 0.9, 0.9),
			CFrame.new(0, 0, len / 2 - 0.2),
			DARK,
			Enum.Material.Metal
		)
	elseif typeName == "Sniper" then
		-- Снайпер: два пересекающихся кольца, прицел, кожух, дульный тормоз, антенны на корпусе
		addCore(0.45)
		addHalo(1.9, CFrame.Angles(math.rad(70), 0, 0), 1.5)
		addHalo(1.9, CFrame.Angles(math.rad(-70), 0, 0), -1.5)
		-- лазерный целеуказатель вдоль ствола
		local laser = addDeco(
			Enum.PartType.Block,
			Vector3.new(0.05, 0.05, 60),
			CFrame.new(0, 0, -len / 2 - 30),
			color,
			Enum.Material.Neon
		)
		laser.Transparency = 0.6
		for _, side in ipairs({ -1, 1 }) do
			addDeco(
				Enum.PartType.Block,
				Vector3.new(0.3, 0.5, len * 0.55),
				CFrame.new(side * 0.4, 0, len * 0.2),
				DARK,
				Enum.Material.Metal
			)
		end
		addDeco(
			Enum.PartType.Block,
			Vector3.new(0.25, 0.25, 1),
			CFrame.new(0, 0.5, len * 0.1),
			color,
			Enum.Material.Neon
		)
		addDeco(
			Enum.PartType.Cylinder,
			Vector3.new(0.3, 0.9, 0.9),
			CFrame.new(0, 0, -len / 2 + 0.2) * RING_ALONG_Z,
			DARK,
			Enum.Material.Metal
		)
		for _, side in ipairs({ -1, 1 }) do
			local spike = make("Spike", Enum.PartType.Block, Vector3.new(0.2, 3, 0.2), color, Enum.Material.Neon)
			spike.CFrame = CFrame.new(body.Position + Vector3.new(side * 2.1, 0.5, 0))
		end
	elseif typeName == "Tesla" then
		-- Тесла: три горизонтальных кольца-катушки, шаровые молнии и электроды у основания
		addCore(0.6)
		for _, y in ipairs({ -0.8, 0, 0.8 }) do
			addHalo(y == 0 and 2 or 1.6, CFrame.new(0, y, 0), 3)
		end
		for i = 0, 2 do
			local spark = make("Spark", Enum.PartType.Ball, Vector3.new(0.4, 0.4, 0.4), color, Enum.Material.Neon)
			addOrbiter(spark, "Head", 2.4, 5, math.rad(120 * i), 0)
		end
		for i = 0, 3 do
			local around = CFrame.new(padTop) * CFrame.Angles(0, math.rad(90 * i), 0)
			local rod = make("Rod", Enum.PartType.Block, Vector3.new(0.25, 2.6, 0.25), DARK, Enum.Material.Metal)
			rod.CFrame = around * CFrame.new(0, 1.9, -2.1)
			local tip = make("RodTip", Enum.PartType.Ball, Vector3.new(0.6, 0.6, 0.6), color, Enum.Material.Neon)
			tip.CFrame = around * CFrame.new(0, 3.4, -2.1)
		end
	elseif typeName == "Rocket" then
		-- Ракетная: тёмный блок пусковых труб с неоновыми соплами и боковые крылья
		barrel.Color = DARK
		barrel.Material = Enum.Material.Metal
		addCore(0.45)
		addHalo(1.9, CFrame.new(), 1)
		for _, x in ipairs({ -0.4, 0.4 }) do
			for _, y in ipairs({ -0.35, 0.35 }) do
				addDeco(
					Enum.PartType.Cylinder,
					Vector3.new(0.3, 0.55, 0.55),
					CFrame.new(x, y, -len / 2 - 0.1) * RING_ALONG_Z,
					color,
					Enum.Material.Neon
				)
			end
		end
		for _, side in ipairs({ -1, 1 }) do
			addDeco(
				Enum.PartType.Block,
				Vector3.new(0.2, 1.8, 1.2),
				CFrame.new(side * 1.05, 0, 0.3),
				color,
				Enum.Material.Neon
			)
		end
	elseif typeName == "Laser" then
		-- Лазер: длинный излучатель с линзами и быстрые кольца
		addCore(0.5)
		addHalo(1.8, CFrame.Angles(math.rad(90), 0, 0), 5)
		for index, z in ipairs({ -1.2, -0.3, 0.6 }) do
			local d = 0.7 + 0.25 * index
			addDeco(
				Enum.PartType.Cylinder,
				Vector3.new(0.2, d, d),
				CFrame.new(0, 0, z) * RING_ALONG_Z,
				index == 2 and color or DARK,
				index == 2 and Enum.Material.Neon or Enum.Material.Metal
			)
		end
		addDeco(Enum.PartType.Block, Vector3.new(1, 1, 0.8), CFrame.new(0, 0, len / 2 - 0.3), DARK, Enum.Material.Metal)
	elseif typeName == "Miner" then
		-- Майнер: монеты вокруг головы и серверные блоки у основания
		barrel.Transparency = 1
		barrel.CanQuery = false
		addCore(0.5)
		addHalo(2, CFrame.new(0, -1.2, 0), 1.5)
		for i = 0, 2 do
			local coin = make("Coin", Enum.PartType.Cylinder, Vector3.new(0.18, 0.9, 0.9), Color3.fromRGB(255, 220, 40), Enum.Material.Neon)
			addOrbiter(coin, "Head", 2.3, 1.8, math.rad(120 * i), 0, CFrame.Angles(0, math.rad(90), 0))
		end
		for i = 0, 3 do
			local around = CFrame.new(padTop) * CFrame.Angles(0, math.rad(90 * i), 0)
			local server = make("Server", Enum.PartType.Block, Vector3.new(1, 1.6, 0.8), DARK, Enum.Material.Metal)
			server.CFrame = around * CFrame.new(0, 1.4, -2.15)
			local led = make("Led", Enum.PartType.Block, Vector3.new(0.7, 0.18, 0.1), color, Enum.Material.Neon)
			led.CFrame = around * CFrame.new(0, 1.7, -2.58)
		end
	else
		-- Ледяная: сильное ядро, два кольца, катушки на излучателе, кристаллы вокруг основания
		addCore(0.6)
		addHalo(1.9, CFrame.Angles(math.rad(60), 0, 0), 2)
		addHalo(1.9, CFrame.Angles(math.rad(-60), 0, 0), -2)
		-- ледяные осколки кружат вокруг головы
		for i = 0, 3 do
			local shard = make("Shard", Enum.PartType.Block, Vector3.new(0.35, 0.9, 0.35), color, Enum.Material.Neon)
			shard.Transparency = 0.25
			addOrbiter(shard, "Head", 2.3, -2.5, math.rad(90 * i), 0, CFrame.Angles(0, 0, math.rad(20)))
		end
		for _, z in ipairs({ -0.6, 0, 0.6 }) do
			addDeco(
				Enum.PartType.Cylinder,
				Vector3.new(0.25, 1.5, 1.5),
				CFrame.new(0, 0, z) * RING_ALONG_Z,
				color,
				Enum.Material.Neon
			)
		end
		for i = 0, 3 do
			local crystal = make("Crystal", Enum.PartType.Block, Vector3.new(0.6, 2.2, 0.6), color, Enum.Material.Neon)
			crystal.Transparency = 0.3
			crystal.CFrame = CFrame.new(padTop)
				* CFrame.Angles(0, math.rad(90 * i), 0)
				* CFrame.new(0, 1.2, -2.2)
				* CFrame.Angles(math.rad(-20), 0, math.rad(45))
		end
	end

	-- броневые пластины кружат вокруг корпуса (тёмная плита + неоновая кромка)
	for i = 0, 2 do
		local phase = math.rad(120 * i)
		local plate = make("Plate", Enum.PartType.Block, Vector3.new(1.1, 2.2, 0.25), DARK, Enum.Material.Metal)
		addOrbiter(plate, "Body", 2.8, 0.8, phase, 0.4, CFrame.new())
		local plateEdge = make("PlateEdge", Enum.PartType.Block, Vector3.new(1.1, 2.2, 0.06), color, Enum.Material.Neon)
		addOrbiter(plateEdge, "Body", 2.8, 0.8, phase, 0.4, CFrame.new(0, 0, -0.15))
	end

	-- луч-маяк в небо над головой
	local beacon = make("Beacon", Enum.PartType.Cylinder, Vector3.new(36, 0.25, 0.25), color, Enum.Material.Neon)
	beacon.Transparency = 0.65
	table.insert(floaters, {
		Part = beacon,
		K = 1,
		Flat = false,
		Fixed = true,
		Tilt = CFrame.new(0, 18, 0) * UPRIGHT,
		Spin = 0,
	})

	-- пульсирующее голографическое кольцо на земле
	local glow = make("Glow", Enum.PartType.Cylinder, Vector3.new(0.1, 7, 7), color, Enum.Material.Neon)
	glow.CFrame = CFrame.new(padTop + Vector3.new(0, 0.12, 0)) * UPRIGHT
	glow.Transparency = 0.6

	-- свечение и искры вокруг головы
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 16
	light.Brightness = 2
	light.Shadows = false
	light.Parent = head

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(color)
	sparks.LightEmission = 1
	sparks.Rate = 10
	sparks.Lifetime = NumberRange.new(0.8, 1.4)
	sparks.Speed = NumberRange.new(1, 3)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Parent = head

	-- надпись с уровнем над головой
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(70, 20)
	gui.AlwaysOnTop = true
	gui.Parent = head

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.SciFi
	label.TextSize = 16
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.4
	label.Parent = gui

	local tower = {
		Pad = pad,
		Type = typeName,
		Level = 1,
		Invested = base.Cost, -- сколько денег вложено (для продажи)
		Color = color,
		Parts = parts,
		Make = make,
		Rings = {},
		Floaters = floaters,
		Orbiters = orbiters,
		Glow = glow,
		Deco = deco,
		Body = body,
		Head = head,
		HeadBase = head.Position,
		Phase = math.random() * 6.28, -- чтобы башни парили не синхронно
		Barrel = barrel,
		BarrelLength = barrelSize.Z,
		AimDir = Vector3.new(0, 0, -1),
		Gui = gui,
		Label = label,
		PadColor = pad.Color,
		Cooldown = 0,
		Retarget = 0,
		Target = nil,
		Stats = Config.getTowerStats(typeName, 1),
		Ramp = 0, -- сколько секунд лазер держит одну цель
		RampTarget = nil,
		LaserBeam = nil,
	}
	towers[pad] = tower

	if tower.Stats.RampMax then
		-- постоянный луч лазера: одна деталь, которую двигаем каждый кадр
		local beam = make("LaserBeam", Enum.PartType.Block, Vector3.new(0.2, 0.2, 1), color, Enum.Material.Neon)
		beam.Transparency = 1
		beam.CanQuery = false
		beam.CastShadow = false
		tower.LaserBeam = beam
	end
	if tower.Stats.Income then
		tower.Cooldown = tower.Stats.Cooldown -- первый доход не сразу
	end

	applyLevelVisuals(tower)
	pad.Color = Color3.fromRGB(40, 10, 60)
	syncPad(pad, tower)

	Effects.burst(padTop + Vector3.new(0, 1.5, 0), color, 16, 14, 0.7)
	Effects.pulse(padTop + Vector3.new(0, 0.3, 0), color, 7)
end

local function removeTower(pad)
	local tower = towers[pad]
	if not tower then
		return
	end
	towers[pad] = nil
	pad.Color = tower.PadColor
	for _, part in ipairs(tower.Parts) do
		part:Destroy()
	end
	syncPad(pad, nil)
end

-- Запросы от игроков. Сервер перепроверяет всё сам: клиенту доверять нельзя.

placeRemote.OnServerEvent:Connect(function(player, pad, typeName)
	if workspace:GetAttribute("GameState") or not player:GetAttribute("InArena") then
		return
	end
	if not isValidPad(pad) or typeof(typeName) ~= "string" then
		return
	end
	local base = Config.Towers[typeName]
	if not base or towers[pad] then
		return
	end

	if base.MaxCount then
		local count = 0
		for _, tower in pairs(towers) do
			if tower.Type == typeName then
				count += 1
			end
		end
		if count >= base.MaxCount then
			notify(player, string.format("%s: не больше %d на карте", base.Name, base.MaxCount))
			return
		end
	end

	local money = getMoney()
	if money < base.Cost then
		notify(player, "Не хватает денег: нужно $" .. base.Cost)
		return
	end

	setMoney(money - base.Cost)
	createTower(pad, typeName)
end)

upgradeRemote.OnServerEvent:Connect(function(player, pad)
	if workspace:GetAttribute("GameState") or not player:GetAttribute("InArena") then
		return
	end
	if not isValidPad(pad) then
		return
	end
	local tower = towers[pad]
	if not tower or tower.Level >= Config.MaxTowerLevel then
		return
	end

	local cost = Config.getUpgradeCost(tower.Type, tower.Level)
	local money = getMoney()
	if money < cost then
		notify(player, "Не хватает денег: нужно $" .. cost)
		return
	end

	setMoney(money - cost)
	tower.Level += 1
	tower.Invested += cost
	tower.Stats = Config.getTowerStats(tower.Type, tower.Level)
	applyLevelVisuals(tower)
	syncPad(pad, tower)

	local gold = Color3.fromRGB(255, 235, 0)
	Effects.burst(tower.Head.Position, gold, 24, 16, 0.7)
	Effects.pulse(tower.Body.Position - Vector3.new(0, 1.5, 0), gold, 9)
end)

sellRemote.OnServerEvent:Connect(function(player, pad)
	if workspace:GetAttribute("GameState") or not player:GetAttribute("InArena") then
		return
	end
	if not isValidPad(pad) then
		return
	end
	local tower = towers[pad]
	if not tower then
		return
	end

	setMoney(getMoney() + math.floor(tower.Invested * Config.SellRefund))
	Effects.burst(tower.Head.Position, Color3.fromRGB(255, 0, 170), 14, 12, 0.6)
	removeTower(pad)
end)

-- Новая игра: GameLoop меняет атрибут Round, и мы убираем все башни
workspace:GetAttributeChangedSignal("Round"):Connect(function()
	for pad in pairs(towers) do
		removeTower(pad)
	end
end)

-- Ищем цель: враг в радиусе, который дальше всех прошёл по пути
local function findTarget(tower)
	local origin = tower.Head.Position
	local best = nil
	local bestProgress = -1

	for _, enemy in ipairs(EnemyService.Enemies) do
		if enemy.Alive then
			local distance = (enemy.Part.Position - origin).Magnitude
			if distance <= tower.Stats.Range and enemy.Progress > bestProgress then
				best = enemy
				bestProgress = enemy.Progress
			end
		end
	end

	return best
end

local function muzzle(tower)
	return tower.Barrel.Position + tower.AimDir * (tower.BarrelLength / 2)
end

-- Все живые враги рядом с точкой (отдельный список: его можно обходить, нанося урон)
local function enemiesNear(position, radius)
	local list = {}
	for _, enemy in ipairs(EnemyService.Enemies) do
		if enemy.Alive and (enemy.Part.Position - position).Magnitude <= radius then
			table.insert(list, enemy)
		end
	end
	return list
end

-- Тесла: молния бьёт цель и перепрыгивает на ближайших соседей
local function shootChain(tower, enemy)
	local stats = tower.Stats
	local from = muzzle(tower)
	local damage = stats.Damage
	local struck = {}
	local current = enemy

	for _ = 0, stats.ChainCount do
		local position = current.Part.Position
		struck[current] = true

		Effects.beam(from, position, stats.Color, 0.2)
		Effects.burst(position, stats.Color, 5, 10, 0.4)
		EnemyService.damage(current, math.floor(damage + 0.5))

		-- ищем следующую жертву
		local nextEnemy, nearest = nil, math.huge
		for _, other in ipairs(enemiesNear(position, stats.ChainRange)) do
			local distance = (other.Part.Position - position).Magnitude
			if not struck[other] and distance < nearest then
				nextEnemy, nearest = other, distance
			end
		end
		if not nextEnemy then
			break
		end

		from = position
		current = nextEnemy
		damage *= stats.ChainFalloff
	end
end

-- Ракеты в полёте
local rockets = {}
local rocketsFolder = workspace:WaitForChild("Effects")

local function launchRocket(tower, enemy)
	local stats = tower.Stats
	local from = muzzle(tower)

	local part = Instance.new("Part")
	part.Name = "Rocket"
	part.Size = Vector3.new(0.5, 0.5, 1.6)
	part.Color = stats.Color
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = CFrame.lookAt(from, enemy.Part.Position)
	part.Parent = rocketsFolder

	-- огненный след
	local trail = Instance.new("ParticleEmitter")
	trail.Color = ColorSequence.new(stats.Color)
	trail.LightEmission = 1
	trail.Rate = 40
	trail.Lifetime = NumberRange.new(0.2, 0.4)
	trail.Speed = NumberRange.new(0, 1)
	trail.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Parent = part

	Effects.burst(from, stats.Color, 6, 8, 0.5)

	table.insert(rockets, {
		Part = part,
		Position = from,
		Target = enemy,
		Goal = enemy.Part.Position,
		Stats = stats,
	})
end

local function updateRockets(dt)
	for i = #rockets, 1, -1 do
		local rocket = rockets[i]
		-- ракета самонаводящаяся; если цель погибла, летит в её последнее место
		if rocket.Target.Alive then
			rocket.Goal = rocket.Target.Part.Position
		end

		local offset = rocket.Goal - rocket.Position
		local step = rocket.Stats.RocketSpeed * dt

		if offset.Magnitude <= step then
			table.remove(rockets, i)
			rocket.Part:Destroy()

			Effects.burst(rocket.Goal, rocket.Stats.Color, 22, 18, 0.8)
			Effects.pulse(rocket.Goal, rocket.Stats.Color, rocket.Stats.SplashRadius)
			for _, enemy in ipairs(enemiesNear(rocket.Goal, rocket.Stats.SplashRadius)) do
				EnemyService.damage(enemy, rocket.Stats.Damage)
			end
		else
			rocket.Position += offset.Unit * step
			rocket.Part.CFrame = CFrame.lookAt(rocket.Position, rocket.Goal)
		end
	end
end

local function clearRockets()
	for _, rocket in ipairs(rockets) do
		rocket.Part:Destroy()
	end
	table.clear(rockets)
end

-- Лазер: насколько сейчас усилен урон (от 1 до RampMax)
local function rampMultiplier(tower)
	local progress = math.min(tower.Ramp / tower.Stats.RampTime, 1)
	return 1 + (tower.Stats.RampMax - 1) * progress
end

local function updateLaser(tower, target, dt)
	if target ~= tower.RampTarget then
		tower.RampTarget = target
		tower.Ramp = 0
	elseif target then
		tower.Ramp += dt
	end

	local beam = tower.LaserBeam
	if not target then
		beam.Transparency = 1
		return
	end

	local from = muzzle(tower)
	local to = target.Part.Position
	local distance = (to - from).Magnitude
	local width = 0.12 * rampMultiplier(tower) -- луч толстеет вместе с уроном
	beam.Size = Vector3.new(width, width, distance)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	beam.Transparency = 0.15
end

-- Выстрел: действие зависит от характеристик башни
local function shoot(tower, enemy)
	local stats = tower.Stats

	if stats.ChainCount then
		shootChain(tower, enemy)
	elseif stats.SplashRadius then
		launchRocket(tower, enemy)
	elseif stats.RampMax then
		local hit = enemy.Part.Position
		Effects.burst(hit, stats.Color, 2, 8, 0.35)
		EnemyService.damage(enemy, math.floor(stats.Damage * rampMultiplier(tower) + 0.5))
	else
		-- обычный выстрел: луч, вспышки, урон и (для ледяной башни) замедление
		local tip = muzzle(tower)
		local hit = enemy.Part.Position

		Effects.beam(tip, hit, stats.Color, BEAM_THICKNESS[tower.Type] or 0.25)
		Effects.burst(tip, stats.Color, 4, 10, 0.4)
		Effects.burst(hit, stats.Color, 6, 12, 0.5)

		EnemyService.damage(enemy, stats.Damage)
		if stats.SlowFactor then
			EnemyService.slow(enemy, stats.SlowFactor, stats.SlowDuration)
		end
	end
end

-- Майнер: приносит деньги, пока идёт волна
local function updateMiner(tower, dt)
	if workspace:GetAttribute("GameState") or #EnemyService.Enemies == 0 then
		return
	end

	tower.Cooldown -= dt
	if tower.Cooldown > 0 then
		return
	end
	tower.Cooldown = tower.Stats.Cooldown
	setMoney(getMoney() + tower.Stats.Income)

	Effects.burst(tower.Head.Position, tower.Stats.Color, 10, 8, 0.5)
	tower.Label.Text = "+$" .. tower.Stats.Income
	task.delay(1, function()
		tower.Label.Text = "LVL " .. tower.Level
	end)
end

-- Наведение и стрельба боевой башни
local function updateGun(tower, dt)
	tower.Cooldown -= dt
	tower.Retarget -= dt

	-- цель пересматриваем 10 раз в секунду (всегда берём самого дальнего врага).
	-- Лазер держится за свою цель, пока может: иначе урон не успеет вырасти
	if tower.Retarget <= 0 then
		tower.Retarget = 0.1
		if not (tower.Stats.RampMax and tower.Target and tower.Target.Alive) then
			tower.Target = findTarget(tower)
		end
	end

	-- цель могла погибнуть или выйти из радиуса между пересмотрами
	local target = tower.Target
	if target then
		local distance = (target.Part.Position - tower.Head.Position).Magnitude
		if not target.Alive or distance > tower.Stats.Range then
			target = nil
			tower.Target = nil
		end
	end

	if target then
		local direction = target.Part.Position - tower.Head.Position
		if direction.Magnitude > 0.1 then
			updateBarrel(tower, direction.Unit)
		end
	end

	if tower.LaserBeam then
		updateLaser(tower, target, dt)
	end

	if target and tower.Cooldown <= 0 then
		shoot(tower, target)
		tower.Cooldown = tower.Stats.Cooldown
	end
end

-- Новая игра: убираем ракеты, оставшиеся в полёте
workspace:GetAttributeChangedSignal("Round"):Connect(clearRockets)

-- Общий цикл для всех башен
RunService.Heartbeat:Connect(function(dt)
	local t = os.clock()
	updateRockets(dt)

	for _, tower in pairs(towers) do
		-- голова парит, кольца вращаются, ствол и детали едут за головой
		local headPos = tower.HeadBase + Vector3.new(0, math.sin(t * 2 + tower.Phase) * 0.25, 0)
		tower.Head.Position = headPos
		for _, f in ipairs(tower.Floaters) do
			f.Part.CFrame = CFrame.new(headPos) * CFrame.Angles(0, t * f.Spin + tower.Phase, 0) * f.Tilt
		end
		for _, o in ipairs(tower.Orbiters) do
			local center = (o.Center == "Head" and headPos or tower.Body.Position) + Vector3.new(0, o.Y, 0)
			o.Part.CFrame = CFrame.new(center)
				* CFrame.Angles(0, t * o.Speed + o.Phase, 0)
				* CFrame.new(0, 0, -o.Radius)
				* o.Local
		end
		tower.Glow.Transparency = 0.6 + 0.25 * math.sin(t * 3 + tower.Phase)
		updateBarrel(tower, tower.AimDir)

		if tower.Stats.Income then
			updateMiner(tower, dt)
		else
			updateGun(tower, dt)
		end
	end
end)
