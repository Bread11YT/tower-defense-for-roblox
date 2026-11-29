-- Script (обычный Script, не ModuleScript)
-- Куда положить: ServerScriptService
-- Название скрипта: TowerService
-- (ЗАМЕНИТЕ старый код целиком)

local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local EnemyService = require(ServerScriptService:WaitForChild("EnemyService"))

local padsFolder = workspace:WaitForChild("TowerPads")

local towersFolder = Instance.new("Folder")
towersFolder.Name = "Towers"
towersFolder.Parent = workspace

local effectsFolder = Instance.new("Folder")
effectsFolder.Name = "Effects"
effectsFolder.Parent = workspace

-- RemoteEvent'ы для общения с клиентом (создаём из кода, вручную ничего не нужно)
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

-- Ссылка с модели башни на её площадку (клиент по ней понимает, на какую башню кликнули)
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

-- Внешний вид зависит от уровня: чем выше уровень, тем крупнее "голова"
local function applyLevelVisuals(tower)
	local scale = 1 + 0.15 * (tower.Level - 1)
	local headSize = 2.2 * scale
	tower.Head.Size = Vector3.new(headSize, headSize, headSize)
	tower.Head.Position = tower.Body.Position + Vector3.new(0, 2 + headSize / 2, 0)
	tower.Gui.StudsOffset = Vector3.new(0, headSize / 2 + 1, 0)
	tower.Label.Text = "Ур. " .. tower.Level
end

local function createTower(pad, typeName)
	local base = Config.Towers[typeName]

	local body = Instance.new("Part")
	body.Name = "Tower"
	body.Size = Vector3.new(3, 4, 3)
	body.Color = base.Color
	body.Anchored = true
	body.Position = pad.Position + Vector3.new(0, pad.Size.Y / 2 + 2, 0)
	body.Parent = towersFolder
	addPadRef(body, pad)

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Color = base.Color:Lerp(Color3.new(1, 1, 1), 0.4)
	head.Anchored = true
	head.CanCollide = false
	head.Parent = towersFolder
	addPadRef(head, pad)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(70, 20)
	gui.AlwaysOnTop = true
	gui.Parent = head

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 16
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Parent = gui

	local tower = {
		Pad = pad,
		Type = typeName,
		Level = 1,
		Invested = base.Cost, -- сколько денег вложено (для продажи)
		Body = body,
		Head = head,
		Gui = gui,
		Label = label,
		PadColor = pad.Color,
		Cooldown = 0,
		Stats = Config.getTowerStats(typeName, 1),
	}
	towers[pad] = tower

	applyLevelVisuals(tower)
	pad.Color = Color3.fromRGB(70, 70, 70)
	syncPad(pad, tower)
end

local function removeTower(pad)
	local tower = towers[pad]
	if not tower then
		return
	end
	towers[pad] = nil
	pad.Color = tower.PadColor
	tower.Body:Destroy()
	tower.Head:Destroy()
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

-- Выстрел: короткий луч, урон и (для ледяной башни) замедление
local function shoot(tower, enemy)
	local from = tower.Head.Position
	local to = enemy.Part.Position
	local distance = (to - from).Magnitude

	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.Material = Enum.Material.Neon
	beam.Color = tower.Stats.Color
	beam.Size = Vector3.new(0.25, 0.25, distance)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	beam.Parent = effectsFolder
	Debris:AddItem(beam, 0.08)

	EnemyService.damage(enemy, tower.Stats.Damage)
	if tower.Stats.SlowFactor then
		EnemyService.slow(enemy, tower.Stats.SlowFactor, tower.Stats.SlowDuration)
	end
end

-- Общий цикл для всех башен
RunService.Heartbeat:Connect(function(dt)
	for _, tower in pairs(towers) do
		tower.Cooldown -= dt
		if tower.Cooldown <= 0 then
			local target = findTarget(tower)
			if target then
				shoot(tower, target)
				tower.Cooldown = tower.Stats.Cooldown
			end
		end
	end
end)
