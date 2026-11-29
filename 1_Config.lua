-- ModuleScript
-- Куда положить: ReplicatedStorage
-- Название скрипта: Config

local Config = {}

-- Стартовые значения
Config.StartLives = 20
Config.StartMoney = 200
Config.TimeBetweenWaves = 8 -- секунд между волнами

-- Типы врагов
Config.Enemies = {
	Basic = {
		Health = 100,
		Speed = 8, -- studs в секунду
		Reward = 10, -- деньги за убийство
		Damage = 1, -- сколько жизней отнимет, дойдя до базы
		Size = Vector3.new(2, 2, 2),
		Color = Color3.fromRGB(220, 60, 60),
	},
	Fast = {
		Health = 60,
		Speed = 14,
		Reward = 12,
		Damage = 1,
		Size = Vector3.new(1.5, 1.5, 1.5),
		Color = Color3.fromRGB(255, 200, 40),
	},
	Tank = {
		Health = 400,
		Speed = 5,
		Reward = 35,
		Damage = 3,
		Size = Vector3.new(3.5, 3.5, 3.5),
		Color = Color3.fromRGB(90, 90, 200),
	},
}

-- Волны: каждая волна - список групп, группы спавнятся по очереди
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
}

return Config
