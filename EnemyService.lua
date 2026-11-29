-- ModuleScript
-- Куда положить: ServerScriptService
-- Название скрипта: EnemyService
-- (ЗАМЕНИТЕ старый код целиком)

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Theme = require(ReplicatedStorage:WaitForChild("Theme"))
local Effects = require(ServerScriptService:WaitForChild("Effects"))

local EnemyService = {}
EnemyService.Enemies = {} -- список живых врагов (используют башни)

local SLOW_COLOR = Color3.fromRGB(80, 120, 255)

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

-- Вспомогательная функция: декоративная деталь модели врага
local function addPart(model, shape, size, cframe, color, material)
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.Parent = model
	return part
end

-- Создаём модель врага: неоновый дрон с визором, бронёй и свечением
local function createBody(stats, typeName)
	local model = Instance.new("Model")
	model.Name = "Enemy"

	local body = addPart(
		model,
		Enum.PartType.Block,
		stats.Size,
		CFrame.new(0, 0, 0),
		stats.Color,
		Enum.Material.Neon
	)
	body.Name = "Body"
	model.PrimaryPart = body

	local s = stats.Size.X
	local dark = Color3.fromRGB(15, 12, 28)

	-- свечение вокруг дрона
	local light = Instance.new("PointLight")
	light.Color = stats.Color
	light.Range = s * 3
	light.Brightness = 1.5
	light.Shadows = false
	light.Parent = body

	-- тёмные бронепластины по бокам
	for _, side in ipairs({ -1, 1 }) do
		addPart(
			model,
			Enum.PartType.Block,
			Vector3.new(s * 0.15, s * 0.7, s * 0.7),
			body.CFrame * CFrame.new(side * s * 0.52, 0, 0),
			dark,
			Enum.Material.Metal
		)
	end

	-- визор (смотрит вперёд по ходу движения, то есть в сторону -Z)
	addPart(
		model,
		Enum.PartType.Block,
		Vector3.new(s * 0.7, s * 0.16, s * 0.1),
		body.CFrame * CFrame.new(0, s * 0.12, -s * 0.5),
		Color3.new(1, 1, 1),
		Enum.Material.Neon
	)

	-- антенна с огоньком
	addPart(
		model,
		Enum.PartType.Block,
		Vector3.new(s * 0.06, s * 0.4, s * 0.06),
		body.CFrame * CFrame.new(s * 0.25, s * 0.7, 0),
		dark,
		Enum.Material.Metal
	)
	addPart(
		model,
		Enum.PartType.Ball,
		Vector3.new(s * 0.14, s * 0.14, s * 0.14),
		body.CFrame * CFrame.new(s * 0.25, s * 0.95, 0),
		Theme.Yellow,
		Enum.Material.Neon
	)

	if typeName == "Tank" then
		-- тяжёлая броня сверху
		addPart(
			model,
			Enum.PartType.Block,
			Vector3.new(s * 1.05, s * 0.2, s * 1.05),
			body.CFrame * CFrame.new(0, s * 0.55, 0),
			dark,
			Enum.Material.Metal
		)
	elseif typeName == "Boss" then
		-- неоновые шипы
		for _, side in ipairs({ -1, 1 }) do
			addPart(
				model,
				Enum.PartType.Block,
				Vector3.new(s * 0.12, s * 0.6, s * 0.12),
				body.CFrame * CFrame.new(side * s * 0.3, s * 0.65, 0) * CFrame.Angles(0, 0, math.rad(-side * 25)),
				Theme.Cyan,
				Enum.Material.Neon
			)
		end
	end

	-- полоска здоровья
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(60, 8)
	gui.StudsOffset = Vector3.new(0, stats.Size.Y / 2 + 1.8, 0)
	gui.AlwaysOnTop = true
	gui.Parent = body

	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(10, 6, 20)
	back.BorderSizePixel = 0
	back.Parent = gui
	Theme.neonStroke(back, Theme.Purple, 1)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Theme.Cyan
	fill.BorderSizePixel = 0
	fill.Parent = back

	return model, body, fill
end

-- Удаляем врага из игры
local function destroyEnemy(enemy)
	enemy.Alive = false
	local index = table.find(EnemyService.Enemies, enemy)
	if index then
		table.remove(EnemyService.Enemies, index)
	end
	enemy.Model:Destroy()
end

-- Нанести урон врагу (вызывают башни)
function EnemyService.damage(enemy, amount)
	if not enemy.Alive then
		return
	end
	enemy.Health -= amount

	local ratio = math.max(enemy.Health, 0) / enemy.MaxHealth
	enemy.Fill.Size = UDim2.fromScale(ratio, 1)
	enemy.Fill.BackgroundColor3 = Theme.Magenta:Lerp(Theme.Cyan, ratio)

	if enemy.Health <= 0 then
		-- взрыв осколков и ударное кольцо цвета врага (у босса побольше)
		local count = enemy.Stats.Size.X > 5 and 45 or 14
		Effects.burst(enemy.Part.Position, enemy.Stats.Color, count, 16, 0.7)
		Effects.pulse(enemy.Part.Position, enemy.Stats.Color, enemy.Stats.Size.X * 2)

		killedEvent:Fire(enemy.Stats.Reward)
		destroyEnemy(enemy)
	end
end

-- Замедлить врага: factor - множитель скорости (0.5 = вдвое медленнее)
function EnemyService.slow(enemy, factor, duration)
	if not enemy.Alive then
		return
	end
	local now = os.clock()
	-- более сильное замедление перекрывает слабое, а время только продлевается
	if now >= enemy.SlowUntil or factor <= enemy.SlowFactor then
		enemy.SlowFactor = factor
	end
	enemy.SlowUntil = math.max(enemy.SlowUntil, now + duration)
end

-- Убрать всех врагов (для перезапуска игры)
function EnemyService.clearAll()
	for i = #EnemyService.Enemies, 1, -1 do
		destroyEnemy(EnemyService.Enemies[i])
	end
end

-- Создать врага заданного типа.
-- healthMultiplier и speedMultiplier - множители здоровья и скорости (по умолчанию 1)
function EnemyService.spawn(typeName, healthMultiplier, speedMultiplier)
	local stats = Config.Enemies[typeName]
	assert(stats, "Неизвестный тип врага: " .. tostring(typeName))

	local health = math.floor(stats.Health * (healthMultiplier or 1))

	local model, body, fill = createBody(stats, typeName)
	local startPos = positionAt(waypoints[1], stats.Size)

	-- сразу смотрим в сторону второго вейпоинта
	local toNext = positionAt(waypoints[2], stats.Size) - startPos
	local facing = Vector3.new(toNext.X, 0, toNext.Z)
	facing = facing.Magnitude > 0.01 and facing.Unit or Vector3.new(0, 0, -1)

	model:PivotTo(CFrame.lookAt(startPos, startPos + facing))
	model.Parent = enemiesFolder

	local enemy = {
		Model = model,
		Part = body, -- по этой части башни определяют позицию врага
		Fill = fill,
		Stats = stats,
		SpeedMultiplier = speedMultiplier or 1,
		Health = health,
		MaxHealth = health,
		Pos = startPos, -- "настоящая" позиция без покачивания
		Facing = facing,
		Phase = math.random() * 6.28, -- чтобы враги качались не синхронно
		Target = 2, -- индекс вейпоинта, к которому идём
		Progress = 0, -- сколько всего пройдено (башни целятся в самого дальнего)
		SlowUntil = 0,
		SlowFactor = 1,
		Alive = true,
	}
	table.insert(EnemyService.Enemies, enemy)

	return enemy
end

-- Один общий цикл движения для всех врагов
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()

	for i = #EnemyService.Enemies, 1, -1 do
		local enemy = EnemyService.Enemies[i]

		-- замедление: меняем скорость и подкрашиваем врага синим
		local slowed = now < enemy.SlowUntil
		local speed = enemy.Stats.Speed * enemy.SpeedMultiplier * (slowed and enemy.SlowFactor or 1)
		local color = slowed and SLOW_COLOR or enemy.Stats.Color
		if enemy.Part.Color ~= color then
			enemy.Part.Color = color
		end

		local targetPos = positionAt(waypoints[enemy.Target], enemy.Stats.Size)
		local offset = targetPos - enemy.Pos
		local distance = offset.Magnitude
		local step = speed * dt

		if step >= distance then
			-- дошли до вейпоинта
			enemy.Pos = targetPos
			enemy.Progress += distance
			enemy.Target += 1
			if enemy.Target > #waypoints then
				reachedEndEvent:Fire(enemy.Stats.Damage)
				destroyEnemy(enemy)
				continue
			end
		else
			local direction = offset.Unit
			enemy.Pos += direction * step
			enemy.Progress += step

			local flat = Vector3.new(direction.X, 0, direction.Z)
			if flat.Magnitude > 0.01 then
				enemy.Facing = flat.Unit
			end
		end

		-- покачивание вверх-вниз и поворот лицом по направлению движения
		local bob = math.sin(now * 7 + enemy.Phase) * enemy.Stats.Size.Y * 0.1
		local position = enemy.Pos + Vector3.new(0, bob, 0)
		enemy.Model:PivotTo(CFrame.lookAt(position, position + enemy.Facing))
	end
end)

return EnemyService
