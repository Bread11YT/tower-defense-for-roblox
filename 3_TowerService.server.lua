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

-- Повернуть ствол в сторону direction
local function updateBarrel(tower, direction)
	tower.AimDir = direction
	local headPos = tower.Head.Position
	local offset = tower.BarrelLength / 2 + tower.Head.Size.X * 0.25
	tower.Barrel.CFrame = CFrame.lookAt(headPos, headPos + direction) * CFrame.new(0, 0, -offset)
end

-- Внешний вид зависит от уровня: крупнее "голова" и больше светящихся колец
local function applyLevelVisuals(tower)
	local scale = 1 + 0.15 * (tower.Level - 1)
	local headSize = 2.2 * scale
	tower.Head.Size = Vector3.new(headSize, headSize, headSize)
	tower.Head.Position = tower.Body.Position + Vector3.new(0, 2 + headSize / 2, 0)
	tower.Gui.StudsOffset = Vector3.new(0, headSize / 2 + 1.2, 0)
	tower.Label.Text = "LVL " .. tower.Level

	-- по одному кольцу на каждый уровень
	while #tower.Rings < tower.Level do
		local i = #tower.Rings + 1
		local ring = tower.Make(
			"Ring" .. i,
			Enum.PartType.Cylinder,
			Vector3.new(0.3, 3.45, 3.45),
			tower.Color,
			Enum.Material.Neon
		)
		ring.CFrame = CFrame.new(tower.Body.Position + Vector3.new(0, -2 + 0.9 * i, 0))
			* CFrame.Angles(0, 0, math.rad(90))
		table.insert(tower.Rings, ring)
	end

	updateBarrel(tower, tower.AimDir)
end

local function createTower(pad, typeName)
	local base = Config.Towers[typeName]
	local padTop = pad.Position + Vector3.new(0, pad.Size.Y / 2, 0)
	local parts = {}

	-- создаёт деталь башни (закреплённую, без столкновений, со ссылкой на площадку)
	local function make(name, shape, size, color, material)
		local part = Instance.new("Part")
		part.Name = name
		part.Shape = shape
		part.Size = size
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.Parent = towersFolder
		addPadRef(part, pad)
		table.insert(parts, part)
		return part
	end

	-- тёмное металлическое основание
	local baseDisc = make(
		"Base",
		Enum.PartType.Cylinder,
		Vector3.new(0.6, 4.6, 4.6),
		Color3.fromRGB(15, 12, 30),
		Enum.Material.Metal
	)
	baseDisc.CFrame = CFrame.new(padTop + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))

	-- корпус (тёмный цилиндр)
	local body = make(
		"Tower",
		Enum.PartType.Cylinder,
		Vector3.new(4, 3.2, 3.2),
		Color3.fromRGB(20, 18, 40),
		Enum.Material.Metal
	)
	body.CFrame = CFrame.new(padTop + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, 0, math.rad(90))

	-- светящаяся голова
	local head = make(
		"Head",
		Enum.PartType.Ball,
		Vector3.new(2.2, 2.2, 2.2),
		base.Color,
		Enum.Material.Neon
	)

	-- неоновый ствол
	local barrelSize = BARREL_SIZE[typeName] or BARREL_SIZE.Basic
	local barrel = make(
		"Barrel",
		Enum.PartType.Block,
		barrelSize,
		base.Color,
		Enum.Material.Neon
	)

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
	label.TextColor3 = base.Color
	label.TextStrokeTransparency = 0.4
	label.Parent = gui

	local tower = {
		Pad = pad,
		Type = typeName,
		Level = 1,
		Invested = base.Cost, -- сколько денег вложено (для продажи)
		Color = base.Color,
		Parts = parts,
		Make = make,
		Rings = {},
		Body = body,
		Head = head,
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
	}
	towers[pad] = tower

	applyLevelVisuals(tower)
	pad.Color = Color3.fromRGB(40, 10, 60)
	syncPad(pad, tower)

	Effects.burst(padTop + Vector3.new(0, 1.5, 0), base.Color, 16, 14, 0.7)
	Effects.pulse(padTop + Vector3.new(0, 0.3, 0), base.Color, 7)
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
	if workspace:GetAttribute("GameState") then
		return
	end
	if not isValidPad(pad) or typeof(typeName) ~= "string" then
		return
	end
	local base = Config.Towers[typeName]
	if not base or towers[pad] then
		return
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
	if workspace:GetAttribute("GameState") then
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
	if workspace:GetAttribute("GameState") then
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

-- Выстрел: луч от дула, вспышки, урон и (для ледяной башни) замедление
local function shoot(tower, enemy)
	local tip = tower.Barrel.Position + tower.AimDir * (tower.BarrelLength / 2)
	local hit = enemy.Part.Position
	local color = tower.Stats.Color

	Effects.beam(tip, hit, color, BEAM_THICKNESS[tower.Type] or 0.25)
	Effects.burst(tip, color, 4, 10, 0.4)
	Effects.burst(hit, color, 6, 12, 0.5)

	EnemyService.damage(enemy, tower.Stats.Damage)
	if tower.Stats.SlowFactor then
		EnemyService.slow(enemy, tower.Stats.SlowFactor, tower.Stats.SlowDuration)
	end
end

-- Общий цикл для всех башен
RunService.Heartbeat:Connect(function(dt)
	for _, tower in pairs(towers) do
		tower.Cooldown -= dt
		tower.Retarget -= dt

		-- цель пересматриваем 10 раз в секунду (всегда берём самого дальнего врага)
		if tower.Retarget <= 0 then
			tower.Retarget = 0.1
			tower.Target = findTarget(tower)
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

			if tower.Cooldown <= 0 then
				shoot(tower, target)
				tower.Cooldown = tower.Stats.Cooldown
			end
		end
	end
end)
