-- Script (обычный Script, не ModuleScript)
-- Куда положить: ServerScriptService
-- Название скрипта: TowerService (НОВЫЙ скрипт)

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

local towers = {}

-- Пока строим один тип башни. Позже выбор типа добавим через интерфейс.
local DEFAULT_TOWER = "Basic"

-- Создаём модель башни на площадке
local function createTower(pad, typeName)
	local stats = Config.Towers[typeName]

	local body = Instance.new("Part")
	body.Name = "Tower"
	body.Size = Vector3.new(3, 4, 3)
	body.Color = stats.Color
	body.Anchored = true
	body.Position = pad.Position + Vector3.new(0, pad.Size.Y / 2 + 2, 0)
	body.Parent = towersFolder

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(2.2, 2.2, 2.2)
	head.Color = stats.Color:Lerp(Color3.new(1, 1, 1), 0.4)
	head.Anchored = true
	head.CanCollide = false
	head.Position = body.Position + Vector3.new(0, 3, 0)
	head.Parent = towersFolder

	local tower = {
		Body = body,
		Head = head,
		Stats = stats,
		Cooldown = 0,
	}
	table.insert(towers, tower)
	return tower
end

-- Покупка башни по клику на площадку
local function onPadClicked(pad, player)
	if pad:GetAttribute("Occupied") then
		return -- позже здесь будет улучшение башни
	end

	local stats = Config.Towers[DEFAULT_TOWER]
	local money = workspace:GetAttribute("Money") or 0
	if money < stats.Cost then
		print(player.Name, "- не хватает денег. Нужно:", stats.Cost, "есть:", money)
		return
	end

	workspace:SetAttribute("Money", money - stats.Cost)
	pad:SetAttribute("Occupied", true)
	pad.Color = Color3.fromRGB(70, 70, 70)
	createTower(pad, DEFAULT_TOWER)
end

-- Вешаем ClickDetector на каждую площадку
for _, pad in ipairs(padsFolder:GetChildren()) do
	if pad:IsA("BasePart") then
		local click = Instance.new("ClickDetector")
		click.MaxActivationDistance = 200
		click.Parent = pad
		click.MouseClick:Connect(function(player)
			onPadClicked(pad, player)
		end)
	end
end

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

-- Выстрел: рисуем короткий луч и наносим урон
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
	beam.Parent = workspace
	Debris:AddItem(beam, 0.08)

	EnemyService.damage(enemy, tower.Stats.Damage)
end

-- Общий цикл для всех башен
RunService.Heartbeat:Connect(function(dt)
	for _, tower in ipairs(towers) do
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
