-- Script (обычный Script, не LocalScript)
-- Куда положить: ServerScriptService
-- Название скрипта: GameLoop

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local EnemyService = require(ServerScriptService:WaitForChild("EnemyService"))

-- Состояние игры хранится в атрибутах Workspace (удобно читать из интерфейса)
local lives = Config.StartLives
local money = Config.StartMoney
local gameOver = false

local function syncState(wave)
	workspace:SetAttribute("Lives", lives)
	workspace:SetAttribute("Money", money)
	if wave then
		workspace:SetAttribute("Wave", wave)
	end
end

syncState(0)

-- Враг убит: начисляем деньги
EnemyService.EnemyKilled:Connect(function(reward)
	money += reward
	syncState()
end)

-- Враг дошёл до базы: отнимаем жизни
EnemyService.EnemyReachedEnd:Connect(function(damage)
	lives = math.max(lives - damage, 0)
	syncState()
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
task.wait(5)

-- Главный цикл
for waveIndex = 1, #Config.Waves do
	if gameOver then
		break
	end

	syncState(waveIndex)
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
