-- Script (обычный Script, не ModuleScript)
-- Куда положить: ServerScriptService
-- Название скрипта: GameLoop
-- (ЗАМЕНИТЕ старый код целиком)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local EnemyService = require(ServerScriptService:WaitForChild("EnemyService"))

local lives = Config.StartLives
local gameOver = false
local round = 0

local function getMoney()
	return workspace:GetAttribute("Money") or 0
end

-- Начало новой игры: сбрасываем всё в исходное состояние
local function resetGame()
	round += 1
	lives = Config.StartLives
	gameOver = false

	EnemyService.clearAll()

	workspace:SetAttribute("Money", Config.StartMoney)
	workspace:SetAttribute("Lives", lives)
	workspace:SetAttribute("Wave", 0)
	workspace:SetAttribute("GameState", nil)
	workspace:SetAttribute("RestartIn", nil)
	-- TowerService следит за этим атрибутом и убирает все башни
	workspace:SetAttribute("Round", round)
end

-- Враг убит: начисляем деньги
EnemyService.EnemyKilled:Connect(function(reward)
	workspace:SetAttribute("Money", getMoney() + reward)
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
	local healthMultiplier = 1 + Config.HealthPerWave * (waveIndex - 1)

	for _, group in ipairs(Config.Waves[waveIndex]) do
		for _ = 1, group.Count do
			if gameOver then
				return
			end
			EnemyService.spawn(group.Type, healthMultiplier)
			task.wait(group.Interval)
		end
	end
end

-- Одна полная игра от первой волны до победы или поражения
local function playGame()
	task.wait(Config.FirstWaveDelay) -- время поставить первые башни

	for waveIndex = 1, #Config.Waves do
		if gameOver then
			break
		end

		workspace:SetAttribute("Wave", waveIndex)
		runWave(waveIndex)

		-- Ждём, пока все враги будут убиты или дойдут до базы
		while #EnemyService.Enemies > 0 and not gameOver do
			task.wait(0.5)
		end

		if gameOver then
			break
		end

		-- Бонус за пройденную волну
		local bonus = Config.WaveBonusBase + Config.WaveBonusPerWave * waveIndex
		workspace:SetAttribute("Money", getMoney() + bonus)

		if waveIndex < #Config.Waves then
			task.wait(Config.TimeBetweenWaves)
		end
	end

	workspace:SetAttribute("GameState", gameOver and "Defeat" or "Victory")
end

-- Ждём первого игрока
if #Players:GetPlayers() == 0 then
	Players.PlayerAdded:Wait()
end

-- Бесконечный цикл игр
while true do
	resetGame()
	playGame()

	-- Обратный отсчёт до новой игры
	for secondsLeft = Config.RestartDelay, 1, -1 do
		workspace:SetAttribute("RestartIn", secondsLeft)
		task.wait(1)
	end
end
