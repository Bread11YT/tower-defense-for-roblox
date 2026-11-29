-- ModuleScript
-- Куда положить: ServerScriptService
-- Название скрипта: EnemyService

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local EnemyService = {}
EnemyService.Enemies = {} -- список живых врагов (пригодится башням)

-- События для игрового цикла
local reachedEndEvent = Instance.new("BindableEvent")
local killedEvent = Instance.new("BindableEvent")
EnemyService.EnemyReachedEnd = reachedEndEvent.Event -- аргумент: урон базе
EnemyService.EnemyKilled = killedEvent.Event -- аргумент: награда

-- Папка для врагов в Workspace
local enemiesFolder = Instance.new("Folder")
enemiesFolder.Name = "Enemies"
enemiesFolder.Parent = workspace

-- Загружаем вейпоинты (части с именами 1, 2, 3... внутри папки Waypoints)
local waypointsFolder = workspace:WaitForChild("Waypoints")
local waypoints = {}
for i = 1, #waypointsFolder:GetChildren() do
	local wp = waypointsFolder:FindFirstChild(tostring(i))
	assert(wp, "В папке Waypoints нет части с именем " .. i)
	table.insert(waypoints, wp)
end

-- Позиция врага над вейпоинтом (чтобы не проваливался в землю)
local function positionAt(wp, enemySize)
	return wp.Position + Vector3.new(0, wp.Size.Y / 2 + enemySize.Y / 2, 0)
end

-- Создаём тело врага и полоску здоровья
local function createBody(stats)
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = stats.Size
	part.Color = stats.Color
	part.Anchored = true
	part.CanCollide = false
	part.Name = "Enemy"

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(60, 8)
	gui.StudsOffset = Vector3.new(0, stats.Size.Y / 2 + 1.5, 0)
	gui.AlwaysOnTop = true
	gui.Parent = part

	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	back.BorderSizePixel = 0
	back.Parent = gui

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(80, 220, 80)
	fill.BorderSizePixel = 0
	fill.Parent = back

	return part, fill
end

-- Удаляем врага из игры
local function destroyEnemy(enemy)
	enemy.Alive = false
	local index = table.find(EnemyService.Enemies, enemy)
	if index then
		table.remove(EnemyService.Enemies, index)
	end
	enemy.Part:Destroy()
end

-- Нанести урон врагу (башни будут вызывать эту функцию)
function EnemyService.damage(enemy, amount)
	if not enemy.Alive then
		return
	end
	enemy.Health -= amount
	enemy.Fill.Size = UDim2.fromScale(math.max(enemy.Health, 0) / enemy.MaxHealth, 1)

	if enemy.Health <= 0 then
		killedEvent:Fire(enemy.Stats.Reward)
		destroyEnemy(enemy)
	end
end

-- Создать врага заданного типа
function EnemyService.spawn(typeName)
	local stats = Config.Enemies[typeName]
	assert(stats, "Неизвестный тип врага: " .. tostring(typeName))

	local part, fill = createBody(stats)
	part.Position = positionAt(waypoints[1], stats.Size)
	part.Parent = enemiesFolder

	local enemy = {
		Part = part,
		Fill = fill,
		Stats = stats,
		Health = stats.Health,
		MaxHealth = stats.Health,
		Target = 2, -- индекс вейпоинта, к которому идём
		Alive = true,
	}
	table.insert(EnemyService.Enemies, enemy)

	-- ВРЕМЕННО для теста: клик по врагу наносит 50 урона.
	-- Удалим, когда появятся башни.
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 500
	click.Parent = part
	click.MouseClick:Connect(function()
		EnemyService.damage(enemy, 50)
	end)

	return enemy
end

-- Один общий цикл движения для всех врагов (эффективнее, чем скрипт на каждого)
RunService.Heartbeat:Connect(function(dt)
	for i = #EnemyService.Enemies, 1, -1 do
		local enemy = EnemyService.Enemies[i]
		local part = enemy.Part
		local targetPos = positionAt(waypoints[enemy.Target], enemy.Stats.Size)
		local offset = targetPos - part.Position
		local distance = offset.Magnitude
		local step = enemy.Stats.Speed * dt

		if step >= distance then
			-- дошли до вейпоинта
			part.Position = targetPos
			enemy.Target += 1
			if enemy.Target > #waypoints then
				reachedEndEvent:Fire(enemy.Stats.Damage)
				destroyEnemy(enemy)
			end
		else
			part.Position += offset.Unit * step
		end
	end
end)

return EnemyService
