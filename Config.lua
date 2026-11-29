-- ModuleScript
-- Куда положить: ReplicatedStorage
-- Название скрипта: Config
-- (ЗАМЕНИТЕ старый код целиком)

local Config = {}

-- Общие настройки
-- (стартовые деньги и жизни теперь зависят от сложности, см. Config.Difficulties)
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

-- Уровни сложности (выбираются в хабе)
Config.DifficultyOrder = { "Easy", "Normal", "Hard", "Nightmare" }
Config.DefaultDifficulty = "Normal"
Config.Difficulties = {
	Easy = {
		Name = "Лёгкий",
		StartMoney = 350,
		StartLives = 30,
		Health = 0.75, -- множитель здоровья врагов
		Speed = 0.9, -- множитель скорости врагов
		Reward = 1.2, -- множитель денег за убийство
		Color = Color3.fromRGB(60, 255, 120),
	},
	Normal = {
		Name = "Нормальный",
		StartMoney = 250,
		StartLives = 20,
		Health = 1,
		Speed = 1,
		Reward = 1,
		Color = Color3.fromRGB(0, 255, 240),
	},
	Hard = {
		Name = "Сложный",
		StartMoney = 250,
		StartLives = 15,
		Health = 1.35,
		Speed = 1.1,
		Reward = 0.9,
		Color = Color3.fromRGB(255, 235, 0),
	},
	Nightmare = {
		Name = "Кошмар",
		StartMoney = 225,
		StartLives = 10,
		Health = 1.75,
		Speed = 1.2,
		Reward = 0.8,
		Color = Color3.fromRGB(255, 40, 90),
	},
}

-- Режимы игры
Config.ModeOrder = { "Campaign", "Endless" }
Config.DefaultMode = "Campaign"
Config.Modes = {
	Campaign = { Name = "Кампания", Color = Color3.fromRGB(0, 255, 240) },
	Endless = { Name = "Бесконечный", Color = Color3.fromRGB(255, 0, 170) },
}

-- Бесконечный режим: после последней волны из Config.Waves новые создаются сами
Config.Endless = {
	HealthGrowth = 1.08, -- дополнительно +8% здоровья за каждую новую волну (накапливается)
	BossEvery = 5, -- босс на каждой 5-й волне
}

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

-- Состав волны с номером index. Волны после последней создаются по формуле
function Config.getWave(index)
	if Config.Waves[index] then
		return Config.Waves[index]
	end

	local extra = index - #Config.Waves
	local interval = math.max(0.5 - 0.01 * extra, 0.2)
	-- количество врагов ограничено, чтобы игра не тормозила: дальше растёт только здоровье
	local wave = {
		{ Type = "Basic", Count = math.min(15 + extra * 2, 35), Interval = interval },
		{ Type = "Fast", Count = math.min(10 + extra * 2, 35), Interval = interval * 0.8 },
		{ Type = "Tank", Count = math.min(6 + extra, 20), Interval = interval * 2.5 },
	}
	if index % Config.Endless.BossEvery == 0 then
		table.insert(wave, { Type = "Boss", Count = math.min(1 + math.floor(extra / 10), 5), Interval = 2 })
	end
	return wave
end

-- Множитель здоровья врагов на волне index
function Config.getHealthMultiplier(index, difficultyName)
	local multiplier = 1 + Config.HealthPerWave * (index - 1)
	local extra = index - #Config.Waves
	if extra > 0 then
		multiplier *= Config.Endless.HealthGrowth ^ extra
	end
	return multiplier * Config.Difficulties[difficultyName].Health
end

-- Порядок башен в магазине (клавиши 1-7)
Config.TowerOrder = { "Basic", "Sniper", "Frost", "Tesla", "Rocket", "Laser", "Miner" }

-- Типы башен (характеристики 1 уровня)
Config.Towers = {
	Basic = {
		Name = "Стрелок",
		Short = "Простой и дешёвый",
		Cost = 100,
		Range = 20,
		Damage = 25,
		Cooldown = 0.8,
		Color = Color3.fromRGB(0, 255, 240),
	},
	Sniper = {
		Name = "Снайпер",
		Short = "Дальний и мощный",
		Cost = 250,
		Range = 42,
		Damage = 130,
		Cooldown = 2.4,
		Color = Color3.fromRGB(255, 0, 170),
	},
	Frost = {
		Name = "Ледяная",
		Short = "Замедляет врагов",
		Cost = 175,
		Range = 18,
		Damage = 8,
		Cooldown = 1.0,
		SlowFactor = 0.5, -- враг движется с 50% скорости
		SlowDuration = 2, -- секунд
		Color = Color3.fromRGB(90, 130, 255),
	},
	Tesla = {
		Name = "Тесла",
		Short = "Цепная молния",
		Cost = 275,
		Range = 18,
		Damage = 30,
		Cooldown = 1.1,
		ChainCount = 2, -- на сколько ещё врагов перепрыгивает молния (+1 за уровень)
		ChainRange = 10, -- как далеко может прыгнуть
		ChainFalloff = 0.7, -- каждый прыжок наносит 70% от предыдущего урона
		Color = Color3.fromRGB(255, 235, 0),
	},
	Rocket = {
		Name = "Ракетная",
		Short = "Взрыв по площади",
		Cost = 350,
		Range = 26,
		Damage = 60,
		Cooldown = 2.0,
		SplashRadius = 7, -- радиус взрыва (+1 за уровень)
		RocketSpeed = 55,
		Color = Color3.fromRGB(255, 110, 20),
	},
	Laser = {
		Name = "Лазер",
		Short = "Урон растёт",
		Cost = 325,
		Range = 20,
		Damage = 8,
		Cooldown = 0.2,
		RampMax = 3, -- во сколько раз вырастает урон по одной цели
		RampTime = 3, -- за сколько секунд
		Color = Color3.fromRGB(255, 40, 40),
	},
	Miner = {
		Name = "Майнер",
		Short = "Приносит деньги",
		Cost = 200,
		Range = 0, -- не стреляет
		Cooldown = 5, -- раз во сколько секунд приносит доход
		Income = 15, -- только пока на карте есть враги
		MaxCount = 3, -- больше трёх поставить нельзя
		Color = Color3.fromRGB(60, 255, 120),
	},
}

-- Характеристики башни на нужном уровне
function Config.getTowerStats(typeName, level)
	local base = Config.Towers[typeName]
	local k = level - 1
	local stats = table.clone(base)

	stats.Range = math.floor(base.Range * (1 + 0.1 * k) + 0.5)
	stats.Cooldown = base.Cooldown * (1 - 0.1 * k)
	if base.Damage then
		stats.Damage = math.floor(base.Damage * (1 + 0.6 * k) + 0.5)
	end
	if base.Income then
		stats.Income = math.floor(base.Income * (1 + 0.6 * k) + 0.5)
	end
	if base.ChainCount then
		stats.ChainCount = base.ChainCount + k
	end
	if base.SplashRadius then
		stats.SplashRadius = base.SplashRadius + k
	end

	return stats
end

-- Описание башни для интерфейса (две строки)
function Config.describeTower(typeName, level)
	local stats = Config.getTowerStats(typeName, level)

	if stats.Income then
		return string.format("Доход: $%d раз в %.1f с во время волны\nМаксимум на карте: %d", stats.Income, stats.Cooldown, stats.MaxCount)
	end

	local text = string.format("Урон: %d  Радиус: %d  Ударов/с: %.1f", stats.Damage, stats.Range, 1 / stats.Cooldown)
	local extra = ""
	if stats.SlowFactor then
		extra = "Замедляет врагов"
	elseif stats.ChainCount then
		extra = "Прыжков молнии: " .. stats.ChainCount
	elseif stats.SplashRadius then
		extra = "Радиус взрыва: " .. stats.SplashRadius
	elseif stats.RampMax then
		extra = "Урон растёт до x" .. stats.RampMax .. " на одной цели"
	end
	return text .. "\n" .. extra
end

-- Цена улучшения с текущего уровня на следующий
function Config.getUpgradeCost(typeName, level)
	return math.floor(Config.Towers[typeName].Cost * 0.8 * level)
end

return Config
