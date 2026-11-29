-- Script (обычный Script, не ModuleScript)
-- Куда положить: ServerScriptService
-- Название скрипта: GameLoop
-- (ЗАМЕНИТЕ старый код целиком)
-- Версия с хабом, уровнями сложности и бесконечным режимом

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local EnemyService = require(ServerScriptService:WaitForChild("EnemyService"))

-- Настройки текущего матча (выбираются в хабе)
local difficultyName = Config.DefaultDifficulty
local endless = false

local lives = 0
local gameOver = false
local round = 0

local function getMoney()
	return workspace:GetAttribute("Money") or 0
end

-- Начало новой игры: сбрасываем всё в исходное состояние
local function resetGame()
	round += 1

	difficultyName = workspace:GetAttribute("Difficulty") or Config.DefaultDifficulty
	endless = (workspace:GetAttribute("Mode") or Config.DefaultMode) == "Endless"
	local difficulty = Config.Difficulties[difficultyName]

	lives = difficulty.StartLives
	gameOver = false

	EnemyService.clearAll()

	workspace:SetAttribute("Money", difficulty.StartMoney)
	workspace:SetAttribute("Lives", lives)
	workspace:SetAttribute("Wave", 0)
	workspace:SetAttribute("GameState", nil)
	workspace:SetAttribute("RestartIn", nil)
	-- TowerService следит за этим атрибутом и убирает все башни
	workspace:SetAttribute("Round", round)
end

-- Враг убит: начисляем деньги
EnemyService.EnemyKilled:Connect(function(reward)
	local multiplier = Config.Difficulties[difficultyName].Reward
	workspace:SetAttribute("Money", getMoney() + math.floor(reward * multiplier + 0.5))
end)

-- Враг дошёл до базы: отнимаем жизни
EnemyService.EnemyReachedEnd:Connect(function(damage)
	lives = math.max(lives - damage, 0)
	workspace:SetAttribute("Lives", lives)
	if lives <= 0 then
		gameOver = true
	end
end)

-- Есть ли хоть один игрок на арене (атрибут InArena ставит скрипт Hub)
local function anyoneInArena()
	for _, player in ipairs(Players:GetPlayers()) do
		if player:GetAttribute("InArena") then
			return true
		end
	end
	return false
end

-- Матч нужно остановить: база разрушена или все ушли с арены
local function matchStopped()
	return gameOver or not anyoneInArena()
end

-- Пауза, которая прерывается вместе с матчем. Возвращает true, если можно продолжать
local function pause(seconds)
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if matchStopped() then
			return false
		end
		task.wait(0.25)
	end
	return not matchStopped()
end

-- Спавн одной волны
local function runWave(waveIndex)
	local healthMultiplier = Config.getHealthMultiplier(waveIndex, difficultyName)
	local speedMultiplier = Config.Difficulties[difficultyName].Speed

	for _, group in ipairs(Config.getWave(waveIndex)) do
		for _ = 1, group.Count do
			if matchStopped() then
				return
			end
			EnemyService.spawn(group.Type, healthMultiplier, speedMultiplier)
			task.wait(group.Interval)
		end
	end
end

-- Одна полная игра от первой волны до победы или поражения
local function playGame()
	if not pause(Config.FirstWaveDelay) then -- время поставить первые башни
		return
	end

	local waveIndex = 0
	-- в бесконечном режиме цикл прерывается только поражением или уходом игроков
	while endless or waveIndex < #Config.Waves do
		waveIndex += 1
		workspace:SetAttribute("Wave", waveIndex)
		runWave(waveIndex)

		-- Ждём, пока все враги будут убиты или дойдут до базы
		while #EnemyService.Enemies > 0 and not matchStopped() do
			task.wait(0.5)
		end

		if matchStopped() then
			return
		end

		-- Бонус за пройденную волну
		local bonus = Config.WaveBonusBase + Config.WaveBonusPerWave * waveIndex
		workspace:SetAttribute("Money", getMoney() + bonus)

		if (endless or waveIndex < #Config.Waves) and not pause(Config.TimeBetweenWaves) then
			return
		end
	end
end

-- Бесконечный цикл игр
while true do
	resetGame()

	-- Ждём, пока кто-нибудь войдёт в портал
	while not anyoneInArena() do
		task.wait(0.25)
	end

	resetGame() -- применяем сложность и режим, выбранные перед входом
	playGame()

	-- Если все ушли в хаб, матч просто сбрасывается без экрана победы или поражения
	if anyoneInArena() then
		workspace:SetAttribute("GameState", gameOver and "Defeat" or "Victory")

		-- Обратный отсчёт до возвращения в хаб
		for secondsLeft = Config.RestartDelay, 1, -1 do
			workspace:SetAttribute("RestartIn", secondsLeft)
			task.wait(1)
		end

		for _, player in ipairs(Players:GetPlayers()) do
			player:SetAttribute("InArena", false)
		end
	end
end
