-- ModuleScript
-- Куда положить: ReplicatedStorage
-- Название скрипта: Config
-- (ЗАМЕНИТЕ старый код целиком)

local Config = {}

-- Общие настройки
Config.StartLives = 20
Config.StartMoney = 250
Config.FirstWaveDelay = 10 -- пауза перед первой волной
Config.TimeBetweenWaves = 8 -- пауза между волнами
Config.RestartDelay = 10 -- через сколько секунд после конца игры все вернутся в хаб
Config.WaveBonusBase = 40 -- бонус за пройденную волну: Base + PerWave * номер волны
Config.WaveBonusPerWave = 10
Config.HealthPerWave = 0.12 -- враги крепчают: +12% здоровья за каждую волну

-- Хаб (лобби)
Config.Hub = {
	Title = "NEON DEFENSE", -- название вашей игры на голограмме
	Position = Vector3.new(3000, 200, 0), -- центр пола хаба, подальше от арены
}

-- Башни
Config.MaxTowerLevel = 3
Config.SellRefund = 0.6 -- при продаже возвращается 60% вложенных денег

-- Типы врагов
Config.Enemies = {
	Basic = {
		Health = 100,
		Speed = 8,
		Reward = 10,
		Damage = 1,
		Size = Vector3.new(2, 2, 2),
		Color = Color3.fromRGB(255, 30, 90),
	},
	Fast = {
		Health = 60,
		Speed = 14,
		Reward = 12,
		Damage = 1,
		Size = Vector3.new(1.5, 1.5, 1.5),
		Color = Color3.fromRGB(230, 255, 0),
	},
	Tank = {
		Health = 400,
		Speed = 5,
		Reward = 35,
		Damage = 3,
		Size = Vector3.new(3.5, 3.5, 3.5),
		Color = Color3.fromRGB(160, 70, 255),
	},
	Boss = {
		Health = 2500,
		Speed = 3.5,
		Reward = 200,
		Damage = 10,
		Size = Vector3.new(6, 6, 6),
		Color = Color3.fromRGB(255, 0, 170),
	},
}

-- 10 волн
Config.Waves = {
	{ { Type = "Basic", Count = 5, Interval = 1.2 } },
	{ { Type = "Basic", Count = 8, Interval = 1.0 } },
	{
		{ Type = "Basic", Count = 6, Interval = 1.0 },
		{ Type = "Fast", Count = 5, Interval = 0.7 },
	},
	{
		{ Type = "Fast", Count = 10, Interval = 0.6 },
		{ Type = "Tank", Count = 2, Interval = 2.5 },
	},
	{
		{ Type = "Basic", Count = 10, Interval = 0.8 },
		{ Type = "Tank", Count = 4, Interval = 2.0 },
	},
	{
		{ Type = "Fast", Count = 14, Interval = 0.5 },
		{ Type = "Basic", Count = 10, Interval = 0.7 },
	},
	{
		{ Type = "Tank", Count = 6, Interval = 1.8 },
		{ Type = "Basic", Count = 12, Interval = 0.6 },
	},
	{
		{ Type = "Fast", Count = 18, Interval = 0.4 },
		{ Type = "Tank", Count = 6, Interval = 1.5 },
	},
	{
		{ Type = "Tank", Count = 10, Interval = 1.2 },
		{ Type = "Fast", Count = 15, Interval = 0.4 },
	},
	{
		{ Type = "Basic", Count = 15, Interval = 0.5 },
		{ Type = "Tank", Count = 8, Interval = 1.2 },
		{ Type = "Boss", Count = 1, Interval = 1 },
	},
}

-- Порядок башен в магазине (клавиши 1, 2, 3)
Config.TowerOrder = { "Basic", "Sniper", "Frost" }

-- Типы башен (характеристики 1 уровня)
Config.Towers = {
	Basic = {
		Name = "Стрелок",
		Cost = 100,
		Range = 20,
		Damage = 25,
		Cooldown = 0.8,
		Color = Color3.fromRGB(0, 255, 240),
	},
	Sniper = {
		Name = "Снайпер",
		Cost = 250,
		Range = 42,
		Damage = 130,
		Cooldown = 2.4,
		Color = Color3.fromRGB(255, 0, 170),
	},
	Frost = {
		Name = "Ледяная",
		Cost = 175,
		Range = 18,
		Damage = 8,
		Cooldown = 1.0,
		SlowFactor = 0.5, -- враг движется с 50% скорости
		SlowDuration = 2, -- секунд
		Color = Color3.fromRGB(90, 130, 255),
	},
}

-- Характеристики башни на нужном уровне
function Config.getTowerStats(typeName, level)
	local base = Config.Towers[typeName]
	local k = level - 1
	return {
		Damage = math.floor(base.Damage * (1 + 0.6 * k) + 0.5),
		Range = math.floor(base.Range * (1 + 0.1 * k) + 0.5),
		Cooldown = base.Cooldown * (1 - 0.1 * k),
		SlowFactor = base.SlowFactor,
		SlowDuration = base.SlowDuration,
		Color = base.Color,
	}
end

-- Цена улучшения с текущего уровня на следующий
function Config.getUpgradeCost(typeName, level)
	return math.floor(Config.Towers[typeName].Cost * 0.8 * level)
end

return Config
