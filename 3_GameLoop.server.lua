-- Script (обычный Script, не ModuleScript)
-- Куда положить: ServerScriptService
-- Название скрипта: GameLoop
-- (ЗАМЕНИТЕ старый код целиком)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local EnemyService = require(ServerScriptService:WaitForChild("EnemyService"))

-- Состояние игры хранится в атрибутах Workspace.
-- Деньги меняет не только этот скрипт (башни тоже тратят их), поэтому
-- единственное "настоящее" значение - атрибут Money.
local lives = Config.StartLives
local gameOver = false

workspace:SetAttribute("Money", Config.StartMoney)
workspace:SetAttribute("Lives", lives)
workspace:SetAttribute("Wave", 0)

-- Враг убит: начисляем деньги
EnemyService.EnemyKilled:Connect(function(reward)
	workspace:SetAttribute("Money", (workspace:GetAttribute("Money") or 0) + reward)
end)

-- Враг дошёл до базы: отнимаем жизни
EnemyService.EnemyReachedEnd:Connect(function(damage)
	lives = math.max(lives - damage, 0)
	workspace:SetAttribute("Lives", lives)
	if lives <= 0 then
		gameOver = true
	end
end)

-- Спавн одной волны
local function runWave(waveIndex)
	for _, group in ipairs(Config.Waves[waveIndex]) do
		for _ = 1, group.Count do
			if gameOver then
				return
			end
			EnemyService.spawn(group.Type)
			task.wait(group.Interval)
		end
	end
end

-- Ждём первого игрока
if #Players:GetPlayers() == 0 then
	Players.PlayerAdded:Wait()
end
task.wait(10) -- время, чтобы успеть поставить первые башни

-- Главный цикл
for waveIndex = 1, #Config.Waves do
	if gameOver then
		break
	end

	workspace:SetAttribute("Wave", waveIndex)
	print("Волна", waveIndex)
	runWave(waveIndex)

	-- Ждём, пока все враги будут убиты или дойдут до базы
	while #EnemyService.Enemies > 0 and not gameOver do
		task.wait(0.5)
	end

	if gameOver then
		break
	end
	task.wait(Config.TimeBetweenWaves)
end

if gameOver then
	print("ПОРАЖЕНИЕ")
else
	print("ПОБЕДА!")
end
